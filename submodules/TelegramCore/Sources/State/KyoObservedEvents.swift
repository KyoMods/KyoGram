import Foundation
import Postbox
import SwiftSignalKit

private struct KyoObservedTimestamp: Codable {
    let timestamp: Int32
}

private struct KyoActivityChats: Codable {
    var peerIds: [Int64]
}

private func kyoEventKey(_ kind: Int32, peerId: PeerId) -> ValueBoxKey {
    let key = ValueBoxKey(length: 16)
    key.setInt32(0, value: 0x41535452)
    key.setInt32(4, value: kind)
    key.setInt64(8, value: peerId.toInt64())
    return key
}

func kyoRecordActivityChat(transaction: Transaction, accountPeerId: PeerId, peerId: PeerId, chatId: PeerId) {
    guard peerId != accountPeerId, peerId != chatId, peerId.namespace == Namespaces.Peer.CloudUser,
          transaction.getPeerChatListIndex(chatId) != nil else { return }
    let key = kyoEventKey(4, peerId: peerId)
    var chats: KyoActivityChats
    if let entry = transaction.getPreferencesEntry(key: key) {
        guard let value = entry.get(KyoActivityChats.self) else { return }
        chats = value
    } else {
        chats = KyoActivityChats(peerIds: [])
    }
    let chat = chatId.toInt64()
    guard !chats.peerIds.contains(chat) else { return }
    chats.peerIds.append(chat)
    if chats.peerIds.count > 16 {
        chats.peerIds.removeFirst(chats.peerIds.count - 16)
    }
    transaction.setPreferencesEntry(key: key, value: PreferencesEntry(chats))
}

func kyoRecordObservedActivity(transaction: Transaction, accountPeerId: PeerId, peerId: PeerId, timestamp: Int32) {
    guard peerId != accountPeerId, peerId.namespace == Namespaces.Peer.CloudUser, timestamp >= 1397411401,
          let user = transaction.getPeer(peerId) as? TelegramUser, user.botInfo == nil else {
        return
    }
    if transaction.getPeerChatListIndex(peerId) == nil {
        let chats = transaction.getPreferencesEntry(key: kyoEventKey(4, peerId: peerId))?.get(KyoActivityChats.self)
        guard chats?.peerIds.contains(where: { transaction.getPeerChatListIndex(PeerId($0)) != nil }) == true else { return }
    }
    // A distinct key avoids interpreting earlier message timestamps as online observations.
    let key = kyoEventKey(3, peerId: peerId)
    if let entry = transaction.getPreferencesEntry(key: key) {
        guard let previous = entry.get(KyoObservedTimestamp.self), previous.timestamp < timestamp else { return }
    }
    transaction.setPreferencesEntry(key: key, value: PreferencesEntry(KyoObservedTimestamp(timestamp: timestamp)))
}

private func kyoReadDateKey(_ messageId: MessageId) -> ValueBoxKey {
    let key = ValueBoxKey(length: 24)
    key.setInt32(0, value: 0x41535452)
    key.setInt32(4, value: 2)
    key.setInt64(8, value: messageId.peerId.toInt64())
    key.setInt32(16, value: messageId.namespace)
    key.setInt32(20, value: messageId.id)
    return key
}

func kyoRecordReadDate(transaction: Transaction, messageId: MessageId, timestamp: Int32) {
    guard timestamp >= 1397411401 else { return }
    let key = kyoReadDateKey(messageId)
    if let entry = transaction.getPreferencesEntry(key: key), entry.get(KyoObservedTimestamp.self) == nil { return }
    transaction.setPreferencesEntry(key: key, value: PreferencesEntry(KyoObservedTimestamp(timestamp: timestamp)))
}

func kyoReadDate(transaction: Transaction, messageId: MessageId) -> Int32? {
    return transaction.getPreferencesEntry(key: kyoReadDateKey(messageId))?.get(KyoObservedTimestamp.self)?.timestamp
}

public func kyoObservedActivity(account: Account, peerId: PeerId) -> Signal<Int32?, NoError> {
    let key = kyoEventKey(3, peerId: peerId)
    return account.postbox.preferencesView(keys: [key])
    |> map { view in
        return view.values[key]?.get(KyoObservedTimestamp.self)?.timestamp
    }
    |> distinctUntilChanged
}
