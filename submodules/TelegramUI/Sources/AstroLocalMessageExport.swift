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

struct AstroOwnTextSelection {
    let accountPeerId: PeerId
    let peerId: PeerId
    let revisions: [MessageId: UInt32]

    init?(messages: [Message], selectedIds: Set<MessageId>, accountPeerId: PeerId) {
        guard !selectedIds.isEmpty, selectedIds.count <= AstroChatArchive.maxSelectedMessages,
              messages.count == selectedIds.count, let peerId = messages.first?.id.peerId else {
            return nil
        }
        var revisions: [MessageId: UInt32] = [:]
        for message in messages {
            guard message.id.peerId == peerId, selectedIds.contains(message.id), revisions[message.id] == nil,
                  astroIsExportableOwnText(message, accountPeerId: accountPeerId) else {
                return nil
            }
            revisions[message.id] = message.stableVersion
        }
        self.peerId = peerId
        self.accountPeerId = accountPeerId
        self.revisions = revisions
    }

    func validatedMessages(_ current: [Message]) -> [Message]? {
        guard let reloaded = Self(messages: current, selectedIds: Set(self.revisions.keys), accountPeerId: self.accountPeerId),
              reloaded.peerId == self.peerId, reloaded.revisions == self.revisions else {
            return nil
        }
        return current.sorted { $0.index < $1.index }
    }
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

func astroConfirmExportOwnText(
    context: AccountContext,
    controllerInteraction: ChatControllerInteraction,
    selection: AstroOwnTextSelection,
    isStillSelected: @escaping () -> Bool = { true }
) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    guard context.account.peerId == selection.accountPeerId, controllerInteraction.canReadHistory, isStillSelected() else { return }
    let reportFailure = {
        guard controllerInteraction.canReadHistory else { return }
        controllerInteraction.presentControllerInCurrent(textAlertController(context: context, title: "Cannot Export This Selection", text: "AstroGram exports only ordinary text you sent in one accessible, unprotected private chat. Export is cancelled if any selected message or the local permission state changes or is unavailable.", actions: [
            TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
        ]), nil)
    }
    let count = selection.revisions.count
    let detail = count == 1
        ? "Save this message’s text and send time in a ZIP. Nothing will be sent through Telegram."
        : "Save the text and send time of all \(count) selected messages in one ZIP. Nothing will be sent through Telegram."
    let confirm = textAlertController(context: context, title: count == 1 ? "Export Your Message?" : "Export Your Selected Messages?", text: detail, actions: [
        TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {}),
        TextAlertAction(type: .defaultAction, title: "Choose Save Location", action: {
            guard controllerInteraction.canReadHistory, isStillSelected() else { return }
            // Read only the explicit IDs and cached peer data again after confirmation.
            // Missing or changed evidence for any message cancels the entire export.
            let peerView = context.account.viewTracker.peerView(selection.peerId, updateData: false)
            let messages = context.engine.data.get(EngineDataMap(
                selection.revisions.keys.map(TelegramEngine.EngineData.Item.Messages.Message.init)
            ))
            let _ = (combineLatest(peerView, messages)
            |> take(1)
            |> deliverOnMainQueue).startStandalone(next: { peerView, messages in
                guard controllerInteraction.canReadHistory, isStillSelected() else { return }
                guard let orderedMessages = selection.validatedMessages(messages.values.compactMap({ $0?._asMessage() })),
                      let peer = peerViewMainPeer(peerView) as? TelegramUser, peer.id == selection.peerId,
                      !peer.isDeleted, peer.botInfo == nil, peer.restrictionInfo == nil,
                      let cached = peerView.cachedData as? CachedUserData, !cached.isBlocked,
                      !cached.flags.contains(.copyProtectionEnabled), !cached.flags.contains(.myCopyProtectionEnabled),
                      case .known(nil) = cached.autoremoveTimeout else {
                    reportFailure()
                    return
                }
                do {
                    let archive = try AstroChatArchive.exportMessages(orderedMessages.map { message in
                        return AstroChatArchive.MessageText(text: message.text, sentAt: Date(timeIntervalSince1970: TimeInterval(message.timestamp)))
                    })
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
