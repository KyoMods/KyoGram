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
    format: AstroOwnTextExportFormat = .zip,
    isStillSelected: @escaping () -> Bool = { true }
) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    guard context.account.peerId == selection.accountPeerId, controllerInteraction.canReadHistory, isStillSelected() else { return }
    let reportFailure = {
        guard controllerInteraction.canReadHistory else { return }
        controllerInteraction.presentControllerInCurrent(textAlertController(context: context, title: "Cannot Export This Selection", text: "AstroGram exports only ordinary text you sent in one accessible, unprotected private chat. Export is cancelled if the selection is too large for this format, or if any selected message or permission state changes or is unavailable.", actions: [
            TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
        ]), nil)
    }
    let count = selection.revisions.count
    let detail = count == 1
        ? "Save this message’s text and send time as a \(format.title). Nothing will be sent through Telegram."
        : "Save the text and send time of all \(count) selected messages as a \(format.title). Nothing will be sent through Telegram."
    let confirm = textAlertController(context: context, title: count == 1 ? "Export Your Message?" : "Export Your Selected Messages?", text: detail, actions: [
        TextAlertAction(type: .genericAction, title: presentationData.strings.Common_Cancel, action: {}),
        TextAlertAction(type: .defaultAction, title: "Choose Save Location", action: {
            guard controllerInteraction.canReadHistory, isStillSelected() else { return }
            // Read only the explicit IDs and cached peer data again after confirmation.
            // Missing or changed evidence for any message cancels the entire export.
            let validated = context.account.postbox.transaction { transaction -> [Message]? in
                guard let peer = transaction.getPeer(selection.peerId) as? TelegramUser, peer.id == selection.peerId,
                      !peer.isDeleted, peer.botInfo == nil, peer.restrictionInfo == nil,
                      let cached = transaction.getPeerCachedData(peerId: selection.peerId) as? CachedUserData,
                      !cached.isBlocked, !cached.flags.contains(.copyProtectionEnabled), !cached.flags.contains(.myCopyProtectionEnabled),
                      case .known(nil) = cached.autoremoveTimeout else {
                    return nil
                }
                return selection.validatedMessages(selection.revisions.keys.compactMap { transaction.getMessage($0) })
            }
            let _ = (validated
            |> deliverOnMainQueue).startStandalone(next: { messages in
                guard controllerInteraction.canReadHistory, isStillSelected() else { return }
                guard let orderedMessages = messages else {
                    reportFailure()
                    return
                }
                do {
                    let url: URL
                    let lifetime: AnyObject
                    if format == .zip {
                        let archive = try AstroChatArchive.exportMessages(orderedMessages.map { message in
                            return AstroChatArchive.MessageText(text: message.text, sentAt: Date(timeIntervalSince1970: TimeInterval(message.timestamp)))
                        })
                        let temporary = try AstroExportTemporaryFile(data: archive)
                        url = temporary.url
                        lifetime = temporary
                    } else {
                        guard let excerpt = astroMakeOwnTextExcerpt(orderedMessages) else {
                            reportFailure()
                            return
                        }
                        let data: Data?
                        switch format {
                        case .zip: data = nil
                        case .png: data = astroRenderTextExcerptPNG(excerpt)
                        case .html: data = excerpt.html()
                        case .json: data = excerpt.json()
                        }
                        guard let data else {
                            reportFailure()
                            return
                        }
                        let temporary = try AstroExcerptTemporaryFile(data: data, format: format)
                        url = temporary.url
                        lifetime = temporary
                    }
                    guard controllerInteraction.canReadHistory, isStillSelected() else { return }
                    let picker = legacyICloudFilePicker(theme: presentationData.theme, mode: .export, url: url, documentTypes: [], completion: { [lifetime] _ in
                        // Retain the protected temporary copy until the native picker has completed.
                        withExtendedLifetime(lifetime) {}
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

func astroChooseOwnTextExport(
    context: AccountContext,
    controllerInteraction: ChatControllerInteraction,
    selection: AstroOwnTextSelection,
    canOfferExcerptFormats: Bool,
    isStillSelected: @escaping () -> Bool = { true }
) {
    guard context.account.peerId == selection.accountPeerId, controllerInteraction.canReadHistory, isStillSelected() else { return }
    // A larger selection can still use the existing bounded ZIP flow.
    guard canOfferExcerptFormats else {
        astroConfirmExportOwnText(context: context, controllerInteraction: controllerInteraction, selection: selection, isStillSelected: isStillSelected)
        return
    }
    let actions: [TextAlertAction] = AstroOwnTextExportFormat.allCases.map { format in
        TextAlertAction(type: .defaultAction, title: format.title, action: {
            astroConfirmExportOwnText(context: context, controllerInteraction: controllerInteraction, selection: selection, format: format, isStillSelected: isStillSelected)
        })
    }
    let cancel = context.sharedContext.currentPresentationData.with { $0.strings.Common_Cancel }
    controllerInteraction.presentControllerInCurrent(textAlertController(context: context, title: "Export Your Text As…", text: "Save only your selected plain text and send times. No author names or attachments are included. Nothing is sent through Telegram.", actions: actions + [
        TextAlertAction(type: .genericAction, title: cancel, action: {})
    ], actionLayout: .vertical), nil)
}
