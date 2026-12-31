import Foundation
import Postbox
import SwiftSignalKit
import TelegramCore
import AccountContext
import KyoSettings

// KYOGRAM: Sends the user's configured daily auto-reply once per private 1-on-1 cloud chat per local calendar day.
final class KyoAutoReplyService {
    private let disposable = MetaDisposable()

    init(context: AccountContextImpl) {
        let accountRecordId = context.account.id.int64
        let accountPeerId = context.account.peerId

        self.disposable.set((context.account.stateManager.notificationMessages
        |> deliverOnMainQueue).startStrict(next: { [weak context] messages in
            guard let context,
                  KyoAutoReplyStore.shared.isEnabled(accountId: accountRecordId),
                  !messages.isEmpty else {
                return
            }

            let privacy = KyoPrivacySettings(accountId: accountPeerId.toInt64())

            for (batch, _, _, threadData) in messages {
                guard threadData == nil else { continue }
                for message in batch {
                    let peerId = message.id.peerId
                    guard peerId.namespace == Namespaces.Peer.CloudUser,
                          peerId != accountPeerId,
                          !peerId.isRepliesOrVerificationCodes,
                          message.id.namespace == Namespaces.Message.Cloud,
                          message.flags.contains(.Incoming),
                          message.author?.id != accountPeerId,
                          message.adAttribute == nil,
                          !message.media.contains(where: { $0 is TelegramMediaAction }),
                          let user = message.peers[peerId] as? TelegramUser,
                          user.botInfo == nil,
                          !user.flags.contains(.isSupport),
                          !user.isDeleted else {
                        continue
                    }

                    guard let reservation = KyoAutoReplyStore.shared.tryReserveReply(
                        accountId: accountRecordId,
                        peerId: peerId.toInt64(),
                        messageTimestamp: TimeInterval(message.timestamp)
                    ) else {
                        continue
                    }

                    var attributes: [MessageAttribute] = []
                    if privacy.defaultsToSilentSending(peerId: peerId.toInt64()) {
                        attributes.append(NotificationInfoMessageAttribute(flags: .muted))
                    }

                    let reply = EnqueueMessage.message(
                        text: reservation.text,
                        attributes: attributes,
                        inlineStickers: [:],
                        mediaReference: nil,
                        threadId: nil,
                        replyToMessageId: nil,
                        replyToStoryId: nil,
                        localGroupingKey: nil,
                        correlationId: nil,
                        bubbleUpEmojiOrStickersets: []
                    )

                    // Deliberately sends without marking the incoming message as read.
                    let _ = (enqueueMessages(account: context.account, peerId: peerId, messages: [reply])
                    |> take(1)
                    |> deliverOnMainQueue).startStandalone(next: { ids in
                        if !ids.contains(where: { $0 != nil }) {
                            KyoAutoReplyStore.shared.rollbackReservation(reservation, accountId: accountRecordId)
                        }
                    })
                }
            }
        }))
    }

    deinit {
        self.disposable.dispose()
    }
}
