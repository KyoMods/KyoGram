import Foundation
import AstroSettings
import Postbox
import SwiftSignalKit

// The database belongs to this account and is discarded on logout. One local
// preference per private peer. Never write into Postbox's synchronized read state.
private func kyoLocalReadKey(_ peerId: PeerId) -> ValueBoxKey {
    let key = ValueBoxKey(length: 12)
    key.setInt32(0, value: 0x4B594C52) // KYLR
    key.setInt64(4, value: peerId.toInt64())
    return key
}

public func kyoRecordLocallyViewedMessage(account: Account, messageId: MessageId) -> Signal<Void, NoError> {
    guard messageId.namespace == Namespaces.Message.Cloud, messageId.id > 0,
          messageId.peerId.namespace == Namespaces.Peer.CloudUser, messageId.peerId != account.peerId,
          !messageId.peerId.isRepliesOrVerificationCodes else { return .complete() }
    return account.postbox.transaction { transaction in
        kyoAdvanceLocalReadMark(transaction: transaction, messageId: messageId)
    }
}

func kyoStoredLocalReadMark(transaction: Transaction, peerId: PeerId) -> KyoLocalReadMark? {
    return transaction.getPreferencesEntry(key: kyoLocalReadKey(peerId))?.get(KyoLocalReadMark.self)
}

func kyoAdvanceLocalReadMark(transaction: Transaction, messageId: MessageId) {
    if let previous = kyoStoredLocalReadMark(transaction: transaction, peerId: messageId.peerId),
       previous.throughId >= messageId.id {
        return
    }
    transaction.setPreferencesEntry(key: kyoLocalReadKey(messageId.peerId), value: PreferencesEntry(KyoLocalReadMark(throughId: messageId.id)))
}

// Both chat-list renderers (including device-only pins) consume these presentation
// copies. Never feed projected counters into the account or synchronization operations.
public func kyoLocallyReadChatListItems(account: Account, items: [EngineChatList.Item]) -> Signal<[EngineChatList.Item], NoError> {
    let candidates: Set<PeerId> = Set(items.compactMap { item in
        guard case let .chatList(peerId) = item.id, peerId.namespace == Namespaces.Peer.CloudUser,
              peerId != account.peerId, !peerId.isRepliesOrVerificationCodes,
              (item.readCounters?.count ?? 0) > 0 else { return nil }
        return peerId
    })
    guard !candidates.isEmpty else { return .single(items) }
    let accountId = account.peerId.toInt64()
    let privacy = AstroPrivacySettings(accountId: accountId)
    let eligible = Signal<Set<PeerId>, NoError> { subscriber in
        let publish = {
            subscriber.putNext(privacy.ghostMode ? Set(candidates.filter { !privacy.hasGhostException(peerId: $0.toInt64()) }) : [])
        }
        let observer = NotificationCenter.default.addObserver(forName: AstroPrivacySettings.publicationDidChange, object: nil, queue: nil) { notification in
            if (notification.object as? NSNumber)?.int64Value == accountId { publish() }
        }
        publish()
        return ActionDisposable { NotificationCenter.default.removeObserver(observer) }
    }
    return eligible
    |> distinctUntilChanged
    |> mapToSignal { peers -> Signal<[EngineChatList.Item], NoError> in
        guard !peers.isEmpty else { return .single(items) }
        return kyoApplyLocalReadMarks(account: account, items: items, peers: peers)
    }
}

private func kyoApplyLocalReadMarks(account: Account, items: [EngineChatList.Item], peers: Set<PeerId>) -> Signal<[EngineChatList.Item], NoError> {
    let keys = Dictionary(uniqueKeysWithValues: peers.map { ($0, kyoLocalReadKey($0)) })
    return account.postbox.preferencesView(keys: Array(keys.values))
    |> mapToSignal { view -> Signal<[EngineChatList.Item], NoError> in
        var marks: [PeerId: KyoLocalReadMark] = [:]
        for (peerId, key) in keys {
            if let mark = view.values[key]?.get(KyoLocalReadMark.self) {
                marks[peerId] = mark
            }
        }
        guard !marks.isEmpty else { return .single(items) }
        return account.postbox.transaction { transaction in
            return items.map { item -> EngineChatList.Item in
                guard case let .chatList(peerId) = item.id, let mark = marks[peerId],
                      let state = item.readCounters?._asReadCounters() else { return item }
                guard let projected = kyoProjectedLocalReadState(transaction: transaction, peerId: peerId, mark: mark, state: state) else { return item }
                return item.withUpdatedCommunitySummary(messages: item.messages, readCounters: EnginePeerReadCounters(state: projected, isMuted: item.isMuted))
            }
        }
    }
}

func kyoProjectedLocalReadState(transaction: Transaction, peerId: PeerId, mark: KyoLocalReadMark, state: CombinedPeerReadState) -> CombinedPeerReadState? {
    var changed = false
    let states = state.states.map { namespace, state -> (MessageId.Namespace, PeerReadState) in
        guard namespace == Namespaces.Message.Cloud,
              case let .idBased(serverRead, outgoing, known, count, manual) = state,
              count > 0, mark.throughId > serverRead else { return (namespace, state) }
        let topId = max(known, transaction.getTopPeerMessageId(peerId: peerId, namespace: namespace)?.id ?? 0)
        let remaining = mark.remainingCount(serverRead: serverRead, serverCount: count, topId: topId) { range in
            return transaction.storedIncomingMessages(peerId: peerId, namespace: namespace, range: range)
        }
        guard count != remaining else { return (namespace, state) }
        changed = true
        return (namespace, .idBased(maxIncomingReadId: serverRead, maxOutgoingReadId: outgoing, maxKnownId: known, count: remaining, markedUnread: manual))
    }
    return changed ? CombinedPeerReadState(states: states) : nil
}
