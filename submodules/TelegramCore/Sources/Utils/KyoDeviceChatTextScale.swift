import Foundation
import KyoSettings
import Postbox
import SwiftSignalKit

private struct KyoDeviceChatTextScaleEntry: Codable {
    let choice: KyoChatTextScale
}

func kyoDeviceChatTextScaleKey(accountRecordId: AccountRecordId, peerId: PeerId) -> ValueBoxKey {
    let key = ValueBoxKey(length: 20)
    key.setInt32(0, value: 0x41534354) // "ASCT", a prefixed KyoGram-only local key.
    key.setInt64(4, value: accountRecordId.int64)
    key.setInt64(12, value: peerId.toInt64())
    return key
}

func kyoCanCustomizeDeviceChatPresentation(account: Account, transaction: Transaction, peerId: PeerId) -> Bool {
    guard peerId != account.peerId, !peerId.isRepliesOrVerificationCodes,
          kyoHistoryAllowsPeer(transaction: transaction, peerId: peerId) else { return false }
    if let user = transaction.getPeer(peerId) as? TelegramUser, user.isDeleted { return false }
    return true
}

private func kyoReadDeviceChatTextScale(account: Account, transaction: Transaction, peerId: PeerId, key: ValueBoxKey) -> KyoChatTextScale? {
    guard kyoCanCustomizeDeviceChatPresentation(account: account, transaction: transaction, peerId: peerId) else { return nil }
    return transaction.getPreferencesEntry(key: key)?.get(KyoDeviceChatTextScaleEntry.self)?.choice ?? .inherit
}

/// The stored value is only a scale choice, never chat names, text or media. Nil is ineligible.
public func kyoDeviceChatTextScale(account: Account, peerId: PeerId, keepUpdated: Bool) -> Signal<KyoChatTextScale?, NoError> {
    guard peerId.namespace == Namespaces.Peer.CloudUser || peerId.namespace == Namespaces.Peer.CloudGroup || peerId.namespace == Namespaces.Peer.CloudChannel else { return .single(nil) }
    let key = kyoDeviceChatTextScaleKey(accountRecordId: account.id, peerId: peerId)
    let read = {
        return account.postbox.transaction { transaction in
            return kyoReadDeviceChatTextScale(account: account, transaction: transaction, peerId: peerId, key: key)
        }
    }
    if !keepUpdated { return read() }
    let keys: [PostboxViewKey] = [.preferences(keys: [key]), .basicPeer(peerId), .cachedPeerData(peerId: peerId)]
    return account.postbox.combinedView(keys: keys)
    |> mapToSignal { _ in read() }
    |> distinctUntilChanged
}

public func kyoSetDeviceChatTextScale(account: Account, peerId: PeerId, choice: KyoChatTextScale) -> Signal<Bool, NoError> {
    return account.postbox.transaction { transaction in
        guard kyoCanCustomizeDeviceChatPresentation(account: account, transaction: transaction, peerId: peerId) else { return false }
        let key = kyoDeviceChatTextScaleKey(accountRecordId: account.id, peerId: peerId)
        if choice == .inherit {
            transaction.updatePreferencesEntry(key: key) { _ in nil }
            return true
        }
        guard let entry = PreferencesEntry(KyoDeviceChatTextScaleEntry(choice: choice)) else { return false }
        transaction.updatePreferencesEntry(key: key) { _ in entry }
        return true
    }
}
