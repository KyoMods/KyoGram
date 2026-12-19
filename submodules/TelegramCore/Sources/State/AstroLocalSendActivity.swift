import AstroSettings
import Foundation
import Postbox
import SwiftSignalKit

private func astroLocalSendDaysKey() -> ValueBoxKey {
    let key = ValueBoxKey(length: 8)
    key.setInt32(0, value: 0x41535452)
    key.setInt32(4, value: 5)
    return key
}

/// The preference lives in this account's Postbox, not shared user defaults.
/// Absence (including an unreadable ledger) means off.
public func astroLocalSendDays(account: Account) -> Signal<AstroLocalSendDays?, NoError> {
    let key = astroLocalSendDaysKey()
    return account.postbox.preferencesView(keys: [key])
    |> map { view in
        return view.values[key]?.get(AstroLocalSendDays.self)
    }
    |> distinctUntilChanged
}

public func astroSetLocalSendDaysEnabled(account: Account, enabled: Bool) -> Signal<Void, NoError> {
    let key = astroLocalSendDaysKey()
    return account.postbox.transaction { transaction -> Void in
        if enabled {
            if transaction.getPreferencesEntry(key: key)?.get(AstroLocalSendDays.self) == nil {
                transaction.setPreferencesEntry(key: key, value: PreferencesEntry(AstroLocalSendDays()))
            }
        } else {
            transaction.setPreferencesEntry(key: key, value: nil)
        }
    }
}

public func astroClearLocalSendDays(account: Account) -> Signal<Void, NoError> {
    let key = astroLocalSendDaysKey()
    return account.postbox.transaction { transaction -> Void in
        guard transaction.getPreferencesEntry(key: key)?.get(AstroLocalSendDays.self) != nil else { return }
        transaction.setPreferencesEntry(key: key, value: PreferencesEntry(AstroLocalSendDays()))
    }
}

private func astroHasOrdinaryTextAttributes(_ attributes: [MessageAttribute], peerId: PeerId) -> Bool {
    return attributes.allSatisfy { attribute in
        switch attribute {
        case _ as OutgoingMessageInfoAttribute, _ as TextEntitiesMessageAttribute,
             _ as OutgoingContentInfoMessageAttribute, _ as WebpagePreviewMessageAttribute:
            return true
        case let notification as NotificationInfoMessageAttribute:
            return !notification.flags.contains(.automaticMessage)
        case let reply as ReplyMessageAttribute:
            return reply.messageId.peerId == peerId && reply.messageId.namespace == Namespaces.Message.Cloud
                && reply.quote == nil && !reply.isQuote
        default:
            // No forwards, restricted, TTL, ephemeral, or unknown attributes.
            return false
        }
    }
}

func astroIsOrdinaryTextAcknowledgment(_ message: StoreMessage, accountPeerId: PeerId) -> Bool {
    return message.authorId == accountPeerId && !message.flags.contains(.Incoming)
        && !message.flags.contains(.CopyProtected) && !message.flags.contains(.WasScheduled)
        && message.threadId == nil && message.groupingKey == nil && message.forwardInfo == nil
        && message.media.isEmpty && !message.text.isEmpty
        && astroHasOrdinaryTextAttributes(message.attributes, peerId: message.id.peerId)
}

func astroRecordOwnTextDelivery(transaction: Transaction, accountPeerId: PeerId, sentMessage: Message, deliveredId: MessageId, deliveredTimestamp: Int32) {
    let key = astroLocalSendDaysKey()
    guard var days = transaction.getPreferencesEntry(key: key)?.get(AstroLocalSendDays.self) else { return }
    let peerId = deliveredId.peerId
    guard deliveredId.namespace == Namespaces.Message.Cloud, deliveredId.id > 0, deliveredTimestamp > 0,
          peerId == sentMessage.id.peerId, sentMessage.id.namespace == Namespaces.Message.Local,
          peerId.namespace == Namespaces.Peer.CloudUser, peerId != accountPeerId,
          !peerId.isRepliesOrVerificationCodes,
          sentMessage.author?.id == accountPeerId, !sentMessage.flags.contains(.Incoming),
          !sentMessage.flags.contains(.WasScheduled), !sentMessage.isCopyProtected(),
          sentMessage.scheduleTime == nil, sentMessage.threadId == nil, sentMessage.groupingKey == nil,
          sentMessage.forwardInfo == nil, sentMessage.media.isEmpty, !sentMessage.text.isEmpty,
          astroHasOrdinaryTextAttributes(sentMessage.attributes, peerId: peerId),
          let user = transaction.getPeer(peerId) as? TelegramUser, !user.isDeleted,
          user.botInfo == nil, user.restrictionInfo == nil,
          let cached = transaction.getPeerCachedData(peerId: peerId) as? CachedUserData,
          !cached.isBlocked, !cached.flags.contains(.copyProtectionEnabled),
          !cached.flags.contains(.myCopyProtectionEnabled), case .known(nil) = cached.autoremoveTimeout else {
        return
    }

    let previous = days
    days.recordDelivery(on: Date(timeIntervalSince1970: TimeInterval(deliveredTimestamp)))
    if days != previous {
        transaction.setPreferencesEntry(key: key, value: PreferencesEntry(days))
    }
}
