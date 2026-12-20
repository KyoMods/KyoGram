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

private func appearancePresetList(context: AccountContext, title: AstroSettingsLabel, entries: @escaping (AstroSettingsLanguage) -> [AppearancePresetEntry], action: @escaping (Int) -> Void) -> ItemListController {
    let state = context.sharedContext.presentationData
    |> map { presentation -> (ItemListControllerState, (ItemListNodeState, (Int) -> Void)) in
        let data = ItemListPresentationData(presentation)
        let language = AstroSettingsLanguage(strings: presentation.strings)
        return (ItemListControllerState(presentationData: data, title: .text(title.display(language)), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries(language), style: .blocks), action))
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
    let entries: (AstroSettingsLanguage) -> [AppearancePresetEntry] = { language in

        let check: (AstroAppearancePreset.Toggle) -> String = { preset.isEnabled($0) ? language.text("AppearancePreset.On", "On", "Вкл.") : language.text("AppearancePreset.Off", "Off", "Выкл.") }
        let glass: String
        switch preset.inlineGlass {
        case .stock: glass = language.text("AppearancePreset.DefaultButtons", "Default Buttons", "Обычные кнопки")
        case .system: glass = language.text("AppearancePreset.SystemGlassWhereAvailable", "System Glass Where Available", "Системный эффект стекла, если доступен")
        case .tinted: glass = language.text("AppearancePreset.AccentTintAndBlur", "Accent Tint and Blur", "Цветной фон с размытием")
        }
        let chatList = [
            language.text("AppearancePreset.ChatListAllAccountsOnThis", "CHAT LIST · ALL ACCOUNTS ON THIS DEVICE", "СПИСОК ЧАТОВ · ВСЕ АККАУНТЫ НА ЭТОМ УСТРОЙСТВЕ"),
            language.text("AppearancePreset.ShorterFolderNames", "Shorter Folder Names", "Короткие названия папок") + ": " + check(.compactFolderTitles),
            language.text("AppearancePreset.CompactChats", "Compact Chats", "Компактный список чатов") + ": " + check(.compactChatRows),
            language.text("AppearancePreset.OneLineMessagePreviews", "One-Line Message Previews", "Текст сообщения в одну строку") + ": " + check(.singleLinePreviews)
        ]
        let effects = [
            language.text("AppearancePreset.ChatEffectsThisAccount", "CHAT EFFECTS · THIS ACCOUNT", "ЭФФЕКТЫ В ЧАТАХ · ЭТОТ АККАУНТ"),
            language.text("AppearancePreset.MessageBubbleGlow", "Message Bubble Glow", "Свечение вокруг сообщений") + ": " + check(.bubbleGlow),
            language.text("AppearancePreset.TurnOffDeletionParticles", "Turn Off Deletion Particles", "Отключить частицы при удалении") + ": " + check(.hideDeleteParticles),
            language.text("AppearancePreset.TextSendLandingPulse", "Text Send Landing Pulse", "Пружинящая анимация отправки") + ": " + check(.sendLandingPulse),
            language.text("AppearancePreset.SlideInNewMessageText", "Slide In New Message Text", "Плавное появление текста") + ": " + check(.risingMessageText),
            language.text("AppearancePreset.WaveTypingIndicator", "Wave Typing Indicator", "Волна в индикаторе набора") + ": " + check(.typingWave),
            language.text("AppearancePreset.MiniAvatarsByGroupSenderNames", "Mini Avatars by Group Sender Names", "Мини-аватары рядом с именами в группах") + ": " + check(.authorMiniAvatar),
            language.text("AppearancePreset.InlineMessageButtons", "Inline Message Buttons", "Кнопки в сообщениях") + ": " + glass
        ]
        return [
            .init(stableId: 0, text: language.text("AppearancePreset.PreviewOnlyNothingChangesUntilYou", "Preview only. Nothing changes until you confirm. Only the settings listed here are replaced.", "Это предпросмотр. До подтверждения ничего не изменится. Будут заменены только перечисленные настройки.")),
            .init(stableId: 1, text: chatList.joined(separator: "\n")),
            .init(stableId: 2, text: effects.joined(separator: "\n")),
            .init(stableId: 3, text: language.text("AppearancePreset.ApplyThisPreset", "Apply This Preset", "Применить этот набор"), isAction: true)
        ]
    }
    var apply: (() -> Void)?
    let controller = appearancePresetList(context: context, title: AstroSettingsLabel("AppearancePreset.PreviewAppearancePreset", "Preview Appearance Preset", "Просмотр набора оформления"), entries: entries, action: { _ in apply?() })
    apply = { [weak controller] in
        guard let controller else { return }
        withCurrentAppearanceAccount(context: context, parent: controller) { controller in
            let strings = context.sharedContext.currentPresentationData.with { $0 }.strings
            let language = AstroSettingsLanguage(strings: strings)
            controller.present(textAlertController(context: context, title: language.text("AppearancePreset.ApplyAppearancePreset", "Apply Appearance Preset?", "Применить набор оформления?"), text: language.text("AppearancePreset.ThisReplacesThreeChatListStyles", "This replaces three chat-list styles for all accounts on this device, and chat effects for this account only. Chats and other settings do not change.", "Три настройки списка чатов изменятся для всех аккаунтов на устройстве, а эффекты в чатах — только для этого аккаунта. Чаты и остальные настройки не изменятся."), actions: [
                TextAlertAction(type: .genericAction, title: strings.Common_Cancel, action: {}),
                TextAlertAction(type: .defaultAction, title: language.text("AppearancePreset.ApplyPreset", "Apply Preset", "Применить набор"), action: { [weak controller] in
                    guard let controller else { return }
                    withCurrentAppearanceAccount(context: context, parent: controller) { controller in
                        preset.apply(accountRecordId: context.account.id.int64)
                        Queue.mainQueue().after(0.35, { [weak controller] in
                            guard let controller else { return }
                            withCurrentAppearanceAccount(context: context, parent: controller) { controller in
                                showAppearancePresetAlert(context: context, parent: controller, title: language.text("AppearancePreset.AppearancePresetApplied", "Appearance Preset Applied", "Набор применён"), text: language.text("AppearancePreset.ReopenAnyChatThatWasAlready", "Reopen any chat that was already open to see its updated effects.", "Чтобы увидеть новые эффекты, заново откройте чаты, которые уже были открыты."))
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
    let entries: (AstroSettingsLanguage) -> [AppearancePresetEntry] = { language in

        return [
            .init(stableId: 0, text: language.text("AppearancePreset.SaveOrOpenAKyogramAppearance", "Save or open a KyoGram appearance preset using Files. It contains only chat-list styling for this device and chat effects for the current account, not chat contents, account information or privacy settings.", "Сохраните или откройте набор оформления KyoGram через «Файлы». В нём только вид списка чатов на этом устройстве и эффекты для текущего аккаунта. Сообщения, данные аккаунта и настройки приватности в набор не входят.")),
            .init(stableId: 1, text: language.text("AppearancePreset.ExportAppearancePreset", "Export Appearance Preset…", "Экспортировать набор…"), isAction: true),
            .init(stableId: 2, text: language.text("AppearancePreset.ImportAppearancePreset", "Import Appearance Preset…", "Импортировать набор…"), isAction: true)
        ]
    }
    var perform: ((Int) -> Void)?
    let controller = appearancePresetList(context: context, title: AstroSettingsLabel("AppearancePreset.AppearancePresets", "Appearance Presets", "Наборы оформления"), entries: entries, action: { perform?($0) })
    perform = { [weak controller] item in
        guard let controller else { return }
        withCurrentAppearanceAccount(context: context, parent: controller) { controller in
            let presentation = context.sharedContext.currentPresentationData.with { $0 }
            let theme = presentation.theme
            let language = AstroSettingsLanguage(strings: presentation.strings)
            if item == 1 {
                do {
                    let preset = AstroAppearancePreset.capture(accountRecordId: context.account.id.int64)
                    let temporary = try AppearancePresetTemporaryFile(data: preset.encode())
                    let picker = legacyICloudFilePicker(theme: theme, mode: .export, url: temporary.url, documentTypes: [], completion: { [temporary] _ in
                        withExtendedLifetime(temporary) {}
                    })
                    controller.present(picker, in: .window(.root))
                } catch {
                    showAppearancePresetAlert(context: context, parent: controller, title: language.text("AppearancePreset.CannotExportPreset", "Cannot Export Preset", "Не удалось экспортировать набор"), text: language.text("AppearancePreset.TheTemporaryAppearancePresetCouldNot", "The temporary appearance preset could not be created.", "Не удалось создать временный файл набора."))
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
                                    showAppearancePresetAlert(context: context, parent: controller, title: language.text("AppearancePreset.CannotOpenPreset", "Cannot Open Preset", "Не удалось открыть набор"), text: language.text("AppearancePreset.ChooseAKyogramAppearancePresetVersion", "Choose a KyoGram Appearance Preset version 1 (.txt, up to 2 KiB). No settings were changed.", "Выберите набор оформления KyoGram версии 1: файл .txt размером до 2 КиБ. Настройки не изменены."))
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
