import Foundation
import AccountContext
import AstroChatArchive
import ChatControllerInteraction
import Display
import LegacyMediaPickerUI
import Postbox
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore

func astroIsExportableOwnText(_ message: Message, accountPeerId: PeerId) -> Bool {
    let peer = message.id.peerId
    guard peer.namespace == Namespaces.Peer.CloudUser, peer != accountPeerId, !peer.isRepliesOrVerificationCodes,
          message.id.namespace == Namespaces.Message.Cloud, message.author?.id == accountPeerId,
          !message.flags.contains(.Incoming), !message.flags.isSending,
          !message.flags.contains(.Failed), !message.flags.contains(.Unsent),
          message.forwardInfo == nil, !message.isCopyProtected(), !message.containsSecretMedia,
          message.autoremoveAttribute == nil, message.autoclearAttribute == nil,
          message.restrictedContentAttribute == nil, message.activeEphemeralReplacementMessage == nil,
          message.media.isEmpty, !message.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          message.text.utf8.count < AstroChatArchive.maxTextBytes else {
        return false
    }
    return true
}

private final class AstroExportTemporaryFile {
    private let directory: URL
    let url: URL

    init(data: Data) throws {
        self.directory = FileManager.default.temporaryDirectory.appendingPathComponent("AstroMessage-" + UUID().uuidString, isDirectory: true)
        self.url = self.directory.appendingPathComponent(AstroChatArchive.zipFilename, isDirectory: false)
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: false, attributes: [.protectionKey: FileProtectionType.complete])
        do {
            try data.write(to: self.url, options: [.atomic, .completeFileProtection])
        } catch {
            try? FileManager.default.removeItem(at: self.directory)
            throw error
        }
    }

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }
}

func astroConfirmExportOwnText(context: AccountContext, controllerInteraction: ChatControllerInteraction, messageId: MessageId) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    guard controllerInteraction.canReadHistory else { return }
    let reportFailure = {
        guard controllerInteraction.canReadHistory else { return }
        controllerInteraction.presentControllerInCurrent(textAlertController(context: context, title: "Cannot Export This Message", text: "AstroGram exports only ordinary text you sent in an accessible, unprotected private chat. Export is unavailable if the local chat state cannot confirm that.", actions: [
            TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
        ]), nil)
    }
    let confirm = textAlertController(context: context, title: "Export Your Message?", text: "Save this message’s text and send time in a local ZIP. Nothing will be sent through Telegram.", actions: [
        TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {}),
        TextAlertAction(type: .defaultAction, title: "Choose Save Location", action: {
            guard controllerInteraction.canReadHistory else { return }
            // Read only the single selected message and already cached peer data
            // again after confirmation; a missing protection state is not permission.
            let peerView = context.account.viewTracker.peerView(messageId.peerId, updateData: false)
            let message = context.engine.data.get(TelegramEngine.EngineData.Item.Messages.Message(id: messageId))
            let _ = (combineLatest(peerView, message)
            |> take(1)
            |> deliverOnMainQueue).startStandalone(next: { peerView, message in
                guard controllerInteraction.canReadHistory else { return }
                guard let message = message?._asMessage(), message.id == messageId,
                      astroIsExportableOwnText(message, accountPeerId: context.account.peerId),
                      let peer = peerViewMainPeer(peerView) as? TelegramUser, peer.id == messageId.peerId,
                      !peer.isDeleted, peer.botInfo == nil, peer.restrictionInfo == nil,
                      let cached = peerView.cachedData as? CachedUserData, !cached.isBlocked,
                      !cached.flags.contains(.copyProtectionEnabled), !cached.flags.contains(.myCopyProtectionEnabled),
                      case .known(nil) = cached.autoremoveTimeout else {
                    reportFailure()
                    return
                }
                do {
                    let archive = try AstroChatArchive.exportMessage(message.text, sentAt: Date(timeIntervalSince1970: TimeInterval(message.timestamp)))
                    let temporary = try AstroExportTemporaryFile(data: archive)
                    let picker = legacyICloudFilePicker(theme: presentationData.theme, mode: .export, url: temporary.url, documentTypes: [], completion: { [temporary] _ in
                        // Retain the protected temporary copy until the native
                        // picker has completed (or been dismissed).
                        withExtendedLifetime(temporary) {}
                    })
                    controllerInteraction.presentControllerInCurrent(picker, nil)
                } catch {
                    reportFailure()
                }
            })
        })
    ])
    controllerInteraction.presentControllerInCurrent(confirm, nil)
}
