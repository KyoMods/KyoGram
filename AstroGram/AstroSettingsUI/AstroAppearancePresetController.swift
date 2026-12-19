import Foundation
import UIKit
import AccountContext
import AstroSettings
import Display
import ItemListUI
import LegacyMediaPickerUI
import PresentationDataUtils
import SwiftSignalKit

private struct AppearancePresetEntry: ItemListNodeEntry {
    let stableId: Int
    let text: String
    var isAction = false

    var section: ItemListSectionId { return self.isAction ? 1 : 0 }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        if self.isAction {
            let action = arguments as! (Int) -> Void
            return ItemListActionItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: self.text, kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { action(self.stableId) })
        }
        return ItemListTextItem(presentationData: presentationData, text: .plain(self.text), sectionId: self.section)
    }
}

private func appearancePresetList(context: AccountContext, title: String, entries: [AppearancePresetEntry], action: @escaping (Int) -> Void) -> ItemListController {
    let state = context.sharedContext.presentationData
    |> map { presentation -> (ItemListControllerState, (ItemListNodeState, (Int) -> Void)) in
        let data = ItemListPresentationData(presentation)
        return (ItemListControllerState(presentationData: data, title: .text(title), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), action))
    }
    return ItemListController(context: context, state: state)
}

private func withCurrentAppearanceAccount(context: AccountContext, parent: ViewController, action: @escaping (ViewController) -> Void) {
    let accountId = context.account.id
    let state = combineLatest(context.sharedContext.activeAccountContexts, context.sharedContext.appLockContext.isPasscodeLocked)
    let _ = (state
    |> take(1)
    |> deliverOnMainQueue).startStandalone(next: { [weak parent] accounts, locked in
        guard let parent, !locked, parent.viewIfLoaded?.window != nil,
              UIApplication.shared.applicationState == .active, accounts.primary?.account.id == accountId else { return }
        action(parent)
    })
}

private func showAppearancePresetAlert(context: AccountContext, parent: ViewController, title: String, text: String) {
    let strings = context.sharedContext.currentPresentationData.with { $0 }.strings
    parent.present(textAlertController(context: context, title: title, text: text, actions: [
        TextAlertAction(type: .defaultAction, title: strings.Common_OK, action: {})
    ]), in: .window(.root))
}

private final class AppearancePresetTemporaryFile {
    private let directory: URL
    let url: URL

    init(data: Data) throws {
        self.directory = FileManager.default.temporaryDirectory.appendingPathComponent("AstroAppearance-" + UUID().uuidString, isDirectory: true)
        self.url = self.directory.appendingPathComponent(AstroAppearancePreset.filename, isDirectory: false)
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: false, attributes: [.protectionKey: FileProtectionType.complete])
        do {
            try data.write(to: self.url, options: [.withoutOverwriting, .completeFileProtection])
        } catch {
            try? FileManager.default.removeItem(at: self.directory)
            throw error
        }
    }

    deinit {
        try? FileManager.default.removeItem(at: self.directory)
    }
}

private func appearancePresetPreview(context: AccountContext, preset: AstroAppearancePreset) -> ViewController {
    let check: (AstroAppearancePreset.Toggle) -> String = { preset.isEnabled($0) ? "On" : "Off" }
    let glass: String
    switch preset.inlineGlass {
    case .stock: glass = "Default Buttons"
    case .system: glass = "System Glass Where Available"
    case .tinted: glass = "Accent Tint and Blur"
    }
    let entries: [AppearancePresetEntry] = [
        .init(stableId: 0, text: "Preview only. Nothing changes until you confirm. Only the settings listed here are replaced."),
        .init(stableId: 1, text: """
        CHAT LIST · ALL ACCOUNTS ON THIS DEVICE
        Shorter Folder Names: \(check(.compactFolderTitles))
        Compact Chats: \(check(.compactChatRows))
        One-Line Message Previews: \(check(.singleLinePreviews))
        """),
        .init(stableId: 2, text: """
        CHAT EFFECTS · THIS ACCOUNT
        Message Bubble Glow: \(check(.bubbleGlow))
        Turn Off Deletion Particles: \(check(.hideDeleteParticles))
        Text Send Landing Pulse: \(check(.sendLandingPulse))
        Slide In New Message Text: \(check(.risingMessageText))
        Wave Typing Indicator: \(check(.typingWave))
        Mini Avatars by Group Sender Names: \(check(.authorMiniAvatar))
        Inline Message Buttons: \(glass)
        """),
        .init(stableId: 3, text: "Apply This Preset", isAction: true)
    ]
    var apply: (() -> Void)?
    let controller = appearancePresetList(context: context, title: "Preview Appearance Preset", entries: entries, action: { _ in apply?() })
    apply = { [weak controller] in
        guard let controller else { return }
        withCurrentAppearanceAccount(context: context, parent: controller) { controller in
            let strings = context.sharedContext.currentPresentationData.with { $0 }.strings
            controller.present(textAlertController(context: context, title: "Apply Appearance Preset?", text: "This replaces three chat-list styles for all accounts on this device, and chat effects for this account only. Chats and other settings do not change.", actions: [
                TextAlertAction(type: .genericAction, title: strings.Common_Cancel, action: {}),
                TextAlertAction(type: .defaultAction, title: "Apply Preset", action: { [weak controller] in
                    guard let controller else { return }
                    withCurrentAppearanceAccount(context: context, parent: controller) { controller in
                        preset.apply(accountRecordId: context.account.id.int64)
                        Queue.mainQueue().after(0.35, { [weak controller] in
                            guard let controller else { return }
                            withCurrentAppearanceAccount(context: context, parent: controller) { controller in
                                showAppearancePresetAlert(context: context, parent: controller, title: "Appearance Preset Applied", text: "Reopen any chat that was already open to see its updated effects.")
                            }
                        })
                    }
                })
            ]), in: .window(.root))
        }
    }
    return controller
}

func astroAppearancePresetController(context: AccountContext) -> ViewController {
    let entries: [AppearancePresetEntry] = [
        .init(stableId: 0, text: "Save or open an AstroGram appearance preset using Files. It contains only chat-list styling for this device and chat effects for the current account, not chat contents, account information or privacy settings."),
        .init(stableId: 1, text: "Export Appearance Preset…", isAction: true),
        .init(stableId: 2, text: "Import Appearance Preset…", isAction: true)
    ]
    var perform: ((Int) -> Void)?
    let controller = appearancePresetList(context: context, title: "Appearance Presets", entries: entries, action: { perform?($0) })
    perform = { [weak controller] item in
        guard let controller else { return }
        withCurrentAppearanceAccount(context: context, parent: controller) { controller in
            let theme = context.sharedContext.currentPresentationData.with { $0 }.theme
            if item == 1 {
                do {
                    let preset = AstroAppearancePreset.capture(accountRecordId: context.account.id.int64)
                    let temporary = try AppearancePresetTemporaryFile(data: preset.encode())
                    let picker = legacyICloudFilePicker(theme: theme, mode: .export, url: temporary.url, documentTypes: [], completion: { [temporary] _ in
                        withExtendedLifetime(temporary) {}
                    })
                    controller.present(picker, in: .window(.root))
                } catch {
                    showAppearancePresetAlert(context: context, parent: controller, title: "Cannot Export Preset", text: "The temporary appearance preset could not be created.")
                }
            } else if item == 2 {
                let picker = legacyICloudFilePicker(theme: theme, documentTypes: ["public.plain-text"], completion: { [weak controller] urls in
                    guard urls.count == 1, let url = urls.first, controller != nil else { return }
                    DispatchQueue.global(qos: .userInitiated).async { [weak controller] in
                        let result = Result {
                            let scoped = url.startAccessingSecurityScopedResource()
                            defer {
                                if scoped { url.stopAccessingSecurityScopedResource() }
                            }
                            return try AstroAppearancePreset.readFile(url)
                        }
                        Queue.mainQueue().after(0.35, { [weak controller] in
                            guard let controller else { return }
                            withCurrentAppearanceAccount(context: context, parent: controller) { controller in
                                switch result {
                                case let .success(preset):
                                    controller.push(appearancePresetPreview(context: context, preset: preset))
                                case .failure:
                                    showAppearancePresetAlert(context: context, parent: controller, title: "Cannot Open Preset", text: "Choose an AstroGram Appearance Preset version 1 (.txt, up to 2 KiB). No settings were changed.")
                                }
                            }
                        })
                    }
                })
                controller.present(picker, in: .window(.root))
            }
        }
    }
    return controller
}
