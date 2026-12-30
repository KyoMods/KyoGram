import Foundation
import UIKit
import UserNotifications
import Intents
import SwiftSignalKit
import TelegramCore
import TelegramUIPreferences
import AccountContext
import AppLock
import KyoSettings

final class KyoBackgroundNotifications {
    private let disposable = MetaDisposable()
    private var recent = Set<String>()
    private var order: [String] = []

    init(context: AccountContextImpl) {
        let accountId = context.account.id
        let accountPeerId = context.account.peerId
        let engine = context.engine
        self.disposable.set((context.account.stateManager.notificationMessages
        |> deliverOnMainQueue).startStrict(next: { [weak self, weak context] messages in
            guard let self, let context, UIApplication.shared.applicationState == .background,
                  KyoSettings().backgroundNotifications, !messages.isEmpty else { return }
            let locked: Signal<Bool, NoError>
            if let appLock = context.sharedContext.appLockContext as? AppLockContextImpl {
                locked = appLock.isPasscodeLocked |> take(1)
            } else {
                locked = .single(true)
            }
            let settings = engine.data.get(
                TelegramEngine.EngineData.Item.NotificationSettings.Global(),
                EngineDataMap(messages.compactMap { item -> TelegramEngine.EngineData.Item.Peer.NotificationSettings? in
                    item.0.first.map { TelegramEngine.EngineData.Item.Peer.NotificationSettings(id: $0.id.peerId) }
                }),
                EngineDataMap(messages.compactMap { item -> TelegramEngine.EngineData.Item.Messages.PeerReadCounters? in
                    item.0.first.map { TelegramEngine.EngineData.Item.Messages.PeerReadCounters(id: $0.id.peerId) }
                })
            )
            let inApp = context.sharedContext.accountManager.sharedData(keys: [ApplicationSpecificSharedDataKeys.inAppNotificationSettings])
            |> take(1)
            |> map { $0.entries[ApplicationSpecificSharedDataKeys.inAppNotificationSettings]?.get(InAppNotificationSettings.self) ?? .defaultSettings }
            let accountInfo = context.sharedContext.activeAccountsWithInfo |> take(1)
            let accountPrivacy = kyoNotificationDisplaySettings(engine: engine) |> take(1)
            let _ = (combineLatest(locked, settings, inApp, accountInfo, accountPrivacy) |> deliverOnMainQueue).startStandalone(next: { [weak self, weak context] isLocked, settings, inApp, accountInfo, hideRecipientAccount in
                guard let self, let context, UIApplication.shared.applicationState == .background, KyoSettings().backgroundNotifications else { return }
                let (global, peerSettings, readCounters) = settings
                for (batch, _, notify, threadData) in messages {
                    guard notify, let message = batch.first, message.author?.id != accountPeerId else { continue }
                    let peerId = message.id.peerId
                    if threadData == nil, let counters = readCounters[peerId], counters.isIncomingMessageIndexRead(message.index) { continue }
                    let category: EngineGlobalNotificationSettings.CategorySettings
                    if peerId.namespace == Namespaces.Peer.CloudUser || peerId.namespace == Namespaces.Peer.SecretChat {
                        category = global.privateChats
                    } else if let channel = message.peers[peerId] as? TelegramChannel, case .broadcast = channel.info {
                        category = global.channels
                    } else {
                        category = global.groupChats
                    }
                    var previews = category.displayPreviews
                    var sound = category.sound != .none
                    if let peer = peerSettings[peerId] {
                        switch peer.displayPreviews { case .default: break; case .show: previews = true; case .hide: previews = false }
                        switch peer.messageSound { case .default: break; case .none: sound = false; default: sound = true }
                    }
                    if let threadData {
                        switch threadData.notificationSettings.displayPreviews { case .default: break; case .show: previews = true; case .hide: previews = false }
                        switch threadData.notificationSettings.messageSound { case .default: break; case .none: sound = false; default: sound = true }
                    }
                    let muted = message.attributes.contains { ($0 as? NotificationInfoMessageAttribute)?.flags.contains(.muted) ?? false }
                    let identifier = "kyo_\(accountId.int64)_\(peerId.toInt64())_\(message.id.namespace)_\(message.id.id)"
                    guard !self.recent.contains(identifier) else { continue }
                    let content = UNMutableNotificationContent()
                    let privacy = kyoNotificationPrivacy(isPasscodeLocked: isLocked, displayName: inApp.displayNameOnLockscreen, displayPreviews: inApp.displayPreviews, peerPreviews: previews, isSecretChat: peerId.namespace == Namespaces.Peer.SecretChat)
                    let presentation = context.sharedContext.currentPresentationData.with { $0 }
                    let recipientName: String?
                    if kyoNotificationShowsRecipient(showPreviews: privacy.showText, accountCount: accountInfo.accounts.count, hideRecipientAccount: hideRecipientAccount), let recipient = accountInfo.accounts.first(where: { $0.account.id == accountId })?.peer {
                        recipientName = recipient.addressName.flatMap { $0.isEmpty ? nil : $0 } ?? recipient.debugDisplayTitle
                    } else {
                        recipientName = nil
                    }
                    if privacy.showName, let peer = message.peers[peerId] {
                        content.title = kyoNotificationTitle(EnginePeer(peer).displayTitle(strings: presentation.strings, displayOrder: presentation.nameDisplayOrder), recipientAccountName: recipientName)
                    } else { content.title = "KyoGram" }
                    let showsText = privacy.showText
                    if privacy.showName, let author = message.author, author.id != peerId {
                        content.subtitle = EnginePeer(author).displayTitle(strings: presentation.strings, displayOrder: presentation.nameDisplayOrder)
                    }
                    var preview = message.text
                    if preview.isEmpty {
                        if message.media.contains(where: { $0 is TelegramMediaImage }) {
                            preview = presentation.strings.Message_Photo
                        } else if let file = message.media.first(where: { $0 is TelegramMediaFile }) as? TelegramMediaFile {
                            if file.isSticker || file.isAnimatedSticker {
                                preview = presentation.strings.Message_Sticker
                            } else if file.isVoice || file.isMusic {
                                preview = presentation.strings.Message_Audio
                            } else if file.isInstantVideo {
                                preview = presentation.strings.Message_VideoMessage
                            } else {
                                preview = file.isVideo ? presentation.strings.Message_Video : presentation.strings.Message_File
                            }
                        } else if message.media.contains(where: { $0 is TelegramMediaMap }) {
                            preview = presentation.strings.Message_Location
                        } else {
                            preview = presentation.strings.Watch_MessageView_Title
                        }
                    }
                    content.body = showsText ? String(preview.prefix(300)) : presentation.strings.Watch_MessageView_Title
                    content.sound = sound && !muted ? .default : nil
                    content.threadIdentifier = "\(accountId.int64)_\(peerId.toInt64())"
                    var info: [AnyHashable: Any] = ["accountId": accountId.int64, "peerId": peerId.toInt64(), "messageId.namespace": message.id.namespace, "messageId.id": message.id.id]
                    if let threadId = message.threadId { info["threadId"] = threadId }
                    content.userInfo = info
                    if !isLocked, let peer = message.peers[peerId], canSendMessagesToPeer(EnginePeer(peer)), peerId.namespace != Namespaces.Peer.SecretChat {
                        content.categoryIdentifier = peerId.namespace == Namespaces.Peer.CloudUser ? "r" : "gr"
                    } else {
                        content.categoryIdentifier = "c"
                    }
                    var displayedContent: UNNotificationContent = content
                    if #available(iOS 15.0, *), showsText, let author = message.author {
                        let authorPeer = EnginePeer(author)
                        let name = authorPeer.displayTitle(strings: presentation.strings, displayOrder: presentation.nameDisplayOrder)
                        let avatar = authorPeer.profileImageRepresentations.first.flatMap { engine.resources.completedResourcePath(id: EngineMediaResource.Id($0.resource.id)) }.flatMap { UIImage(contentsOfFile: $0)?.pngData() }.map { INImage(imageData: $0) }
                        if avatar == nil { Logger.shared.log("KyoNotifications", "Cached sender avatar unavailable") }
                        let recipient = INPerson(personHandle: INPersonHandle(value: "\(accountPeerId.toInt64())", type: .unknown), nameComponents: nil, displayName: nil, image: nil, contactIdentifier: nil, customIdentifier: nil, isMe: true, suggestionType: .none)
                        func makeIntent(senderName: String) -> INSendMessageIntent {
                            let sender = INPerson(personHandle: INPersonHandle(value: "\(accountId.int64)_\(author.id.toInt64())", type: .unknown), nameComponents: nil, displayName: senderName, image: avatar, contactIdentifier: nil, customIdentifier: "\(author.id.toInt64())", isMe: false, suggestionType: .none)
                            let intent = INSendMessageIntent(recipients: [recipient], outgoingMessageType: .outgoingMessageText, content: content.body, speakableGroupName: peerId == author.id ? nil : INSpeakableString(spokenPhrase: content.title), conversationIdentifier: content.threadIdentifier, serviceName: nil, sender: sender, attachments: nil)
                            if let avatar { intent.setImage(avatar, forParameterNamed: \.sender) }
                            return intent
                        }
                        let donatedIntent = makeIntent(senderName: name)
                        let interaction = INInteraction(intent: donatedIntent, response: nil)
                        interaction.direction = .incoming
                        interaction.donate { error in
                            if let error { Logger.shared.log("KyoNotifications", "Communication interaction donation failed: \(error)") }
                        }
                        let displayedIntent = recipientName == nil ? donatedIntent : makeIntent(senderName: kyoNotificationTitle(name, recipientAccountName: recipientName))
                        do {
                            displayedContent = try content.updating(from: displayedIntent)
                        } catch {
                            Logger.shared.log("KyoNotifications", "Communication notification update failed: \(error)")
                        }
                    }
                    let finalContent = displayedContent
                    let center = UNUserNotificationCenter.current()
                    center.getDeliveredNotifications { [weak self] delivered in
                        DispatchQueue.main.async {
                            guard let self else { return }
                            guard UIApplication.shared.applicationState == .background, KyoSettings().backgroundNotifications else { return }
                            guard !self.recent.contains(identifier) else { return }
                            guard !delivered.contains(where: { notification in
                                if notification.request.identifier == identifier { return true }
                                let info = notification.request.content.userInfo
                                return (info["accountId"] as? NSNumber)?.int64Value == accountId.int64
                                    && (info["peerId"] as? NSNumber)?.int64Value == peerId.toInt64()
                                    && (info["messageId.namespace"] as? NSNumber)?.int32Value == message.id.namespace
                                    && (info["messageId.id"] as? NSNumber)?.int32Value == message.id.id
                            }) else { return }
                            self.recent.insert(identifier)
                            self.order.append(identifier)
                            if self.order.count > 2048 { self.recent.remove(self.order.removeFirst()) }
                            center.add(UNNotificationRequest(identifier: identifier, content: finalContent, trigger: nil))
                        }
                    }
                }
            })
        }))
    }

    deinit { self.disposable.dispose() }
}
