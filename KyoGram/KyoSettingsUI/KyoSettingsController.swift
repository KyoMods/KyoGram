import Foundation
import UIKit
import AccountContext
import ActivityKit
import KyoLiveActivity
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData
import TelegramUIPreferences

public extension PresentationStrings {
    var kyoSettingsLanguageCode: String {
        KyoSettingsLanguage.resolvedCode(primary: self.primaryComponent.languageCode, base: self.baseLanguageCode)
    }
}

extension KyoSettingsLanguage {
    init(strings: PresentationStrings) {
        self.init(languageCode: strings.kyoSettingsLanguageCode, resolve: { key, english, russian, arguments in
            strings.kyoText(key, english, russian, arguments: arguments)
        })
    }
}

/// KyoGram's own title follows the selected Telegram pack, including offline translations.
public func kyoSettingsTitle(strings: PresentationStrings) -> String {
    kyoSettingsTitle(language: KyoSettingsLanguage(strings: strings))
}

func kyoSettingsSystemStyle() -> ItemListSystemStyle {
    return KyoSettings().classicSettingsAppearance ? .legacy : .glass
}

private struct KyoMusicSettingsSnapshot: Equatable {
    var appleMusicPlayerUI: Bool
    var appleMusicLyricsEnabled: Bool
    var appleMusicLyricsWordEmulation: Bool
    var appleMusicAutoArtwork: Bool
    var keepAudioInBackground: Bool
    var fullScreenMusic: Bool

    init(settings: KyoMediaSettings) {
        self.appleMusicPlayerUI = settings.appleMusicPlayerUI
        self.appleMusicLyricsEnabled = settings.appleMusicLyricsEnabled
        self.appleMusicLyricsWordEmulation = settings.appleMusicLyricsWordEmulation
        self.appleMusicAutoArtwork = settings.appleMusicAutoArtwork
        self.keepAudioInBackground = settings.keepAudioPlayingInBackground
        self.fullScreenMusic = settings.fullScreenMusicPlayer
    }
}

extension KyoSettingsEntry: ItemListNodeEntry {
    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let actions = arguments as! KyoSettingsScreenActions
        let update = actions.update
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let title = self.label.display(language)
        let detailSubtitle = self.subtitle?.display(language)
        let statusLabel = actions.entryStatus(self, language)

        func disclosure(id: Int) -> ListViewItem {
            return ItemListDisclosureItem(
                presentationData: presentationData,
                systemStyle: kyoSettingsSystemStyle(),
                title: title,
                label: statusLabel,
                labelStyle: .text,
                additionalDetailLabel: detailSubtitle,
                sectionId: self.section,
                style: .blocks,
                action: { update(id, true) }
            )
        }

        switch self {
        case .mediaSettings:
            return disclosure(id: 12)
        case let .appleMusicPlayerUI(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(660, $0) })
        case let .appleMusicLyricsEnabled(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(661, $0) })
        case let .appleMusicLyricsWordEmulation(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(662, $0) })
        case let .appleMusicAutoArtwork(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(663, $0) })
        case let .keepAudioInBackground(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(664, $0) })
        case let .fullScreenMusic(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(665, $0) })
        case .activityPrivacy:
            return disclosure(id: 180)
        case .localAppearanceThemes:
            return disclosure(id: 546)
        case .touchSounds, .appIcon:
            return disclosure(id: self.stableId)
        case .chatEffects:
            return disclosure(id: 540)
        case .appearancePresets:
            return disclosure(id: 541)
        case .previewCache:
            return disclosure(id: 518)
        case .localFolders:
            return disclosure(id: 517)
        case let .classicAppearance(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(514, $0) })
        case let .disableNativeGlass(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(515, $0) })
        case let .showStoryRepost(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(516, $0) })
        case let .botNotice(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(513, $0) })
        case .powerPreferences:
            return disclosure(id: 512)
        case .profilePreferences:
            return disclosure(id: 511)
        case .chatListPreferences:
            return disclosure(id: 510)
        case let .messageSwipeChoice(choice, selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(choice.rawValue, true) })
        case let .messageMenuOption(option, enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(option.rawValue, $0) })
        case let .stickerSize(size, selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(size.rawValue, true) })
        case let .localHistory(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(519, $0) })
        case .localHistoryDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(title), sectionId: self.section)
        case .quickRepliesLink:
            return disclosure(id: 635)
        case .autoReply:
            return disclosure(id: 636)
        case .localHistoryLink:
            return disclosure(id: 521)
        case let .chatOption(option, enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: detailSubtitle, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(option.rawValue, $0) })
        case .localArchivePreview:
            return disclosure(id: 181)
        case .localSendActivity:
            return disclosure(id: 182)
        case let .observedActivity(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(10, $0) })
        case .observedActivityDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(title), sectionId: self.section)
        case let .readDates(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(11, $0) })
        case .readDatesDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(title), sectionId: self.section)
        case let .background(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(1, $0) })
        case .backgroundDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(title), sectionId: self.section)
        case let .extended(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(2, $0) })
        case .extendedDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(title), sectionId: self.section)
        case let .localTranscription(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(3, $0) })
        case .localTranscriptionDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(title), sectionId: self.section)
        case let .foldersAtBottom(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(4, $0) })
        case let .hideTabBar(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(5, $0) })
        case let .disableStorySwipe(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(9, $0) })
        case let .translation(provider, selected):
            let action: Int
            switch provider {
            case .telegram: action = 6
            case .google: action = 7
            case .system: action = 8
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(action, true) })
        case .translationDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(title), sectionId: self.section)
        }
    }
}

public func kyoLocalRouteController(_ route: KyoLocalRoute, context: AccountContext) -> ViewController {
    switch route {
    case .settings: return kyoSettingsController(context: context)
    case .chatList: return kyoChatListPreferencesController(context: context)
    case .profile: return kyoProfilePreferencesController(context: context)
    case .power: return kyoPowerPreferencesController(context: context)
    case .history:
        guard KyoLocalMessageHistory.shared.isEnabled(accountId: context.account.id.int64) else {
            return kyoSettingsController(context: context)
        }
        return kyoLocalHistoryController(context: context)
    }
}

private func kyoSettingsLiveRefreshSignal() -> Signal<Int, NoError> {
    return Signal { subscriber in
        var counter = 0
        subscriber.putNext(0)
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            UserDefaults.didChangeNotification,
            KyoAutoReplyStore.changed,
            KyoPrivacySettings.publicationDidChange,
            KyoPowerPreferences.didChange,
            KyoMediaSettings.musicPreferencesDidChange,
            KyoChatEffectsPreferences.didChange,
            KyoAppearancePreferences.didChange,
            KyoPreviewCachePreferences.didChange,
            KyoChatListPreferences.didChange
        ]
        let tokens = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                counter &+= 1
                subscriber.putNext(counter)
            }
        }
        return ActionDisposable {
            for token in tokens {
                center.removeObserver(token)
            }
        }
    }
}

public func kyoSettingsController(context: AccountContext) -> ViewController {
    let settings = KyoSettings()
    let mediaSettings = KyoMediaSettings()
    let canChangeAppIcon = context.sharedContext.applicationBindings.getAvailableAlternateIcons().isEmpty == false
    let chatOptions = KyoChatOptions()
    let chatAccountId = context.account.peerId.toInt64()
    let archiveAccountId = context.account.id.int64
    let swipeChoice = ValuePromise(chatOptions.swipeChoice(accountId: chatAccountId), ignoreRepeated: true)
    let enabledMenuOptions = ValuePromise(chatOptions.enabledMenuOptions(accountId: chatAccountId), ignoreRepeated: true)
    let stickerSize = ValuePromise(chatOptions.stickerSize(accountId: chatAccountId), ignoreRepeated: true)
    let historyEnabled = ValuePromise(KyoLocalMessageHistory.shared.isEnabled(accountId: archiveAccountId), ignoreRepeated: true)
    let enabledChatOptions = ValuePromise(chatOptions.enabledOptions(accountId: chatAccountId), ignoreRepeated: true)
    let background = ValuePromise(settings.backgroundNotifications, ignoreRepeated: true)
    let extended = ValuePromise(settings.extendedBackgroundNotifications, ignoreRepeated: true)
    let hideTabBar = ValuePromise(settings.hideTabBar, ignoreRepeated: true)
    let disableStorySwipe = ValuePromise(settings.disableStorySwipe, ignoreRepeated: true)
    let observedActivity = ValuePromise(settings.saveObservedActivity(accountId: context.account.peerId.toInt64()), ignoreRepeated: true)
    let readDates = ValuePromise(settings.saveReadDates(accountId: context.account.peerId.toInt64()), ignoreRepeated: true)
    let translationProvider = ValuePromise(settings.translationProvider, ignoreRepeated: true)
    let botNoticeAccountId = context.account.peerId.toInt64()
    let botNotice = ValuePromise(KyoBotNoticePreferences.shared.isEnabled(accountId: botNoticeAccountId), ignoreRepeated: true)
    let classicAppearance = ValuePromise(settings.classicSettingsAppearance, ignoreRepeated: true)
    let showStoryRepost = ValuePromise(settings.showStoryRepostAction, ignoreRepeated: true)
    let musicState = ValuePromise(KyoMusicSettingsSnapshot(settings: mediaSettings), ignoreRepeated: true)
    let experimentalSettings = context.sharedContext.accountManager.sharedData(keys: [ApplicationSpecificSharedDataKeys.experimentalUISettings])
    |> map { data in
        data.entries[ApplicationSpecificSharedDataKeys.experimentalUISettings]?.get(ExperimentalUISettings.self) ?? .defaultSettings
    }
    let rows = combineLatest(context.sharedContext.presentationData, background.get(), extended.get(), experimentalSettings, hideTabBar.get(), translationProvider.get(), disableStorySwipe.get(), observedActivity.get(), readDates.get(), enabledChatOptions.get(), historyEnabled.get(), botNotice.get(), stickerSize.get(), classicAppearance.get(), showStoryRepost.get(), enabledMenuOptions.get(), swipeChoice.get())
    |> map { presentationData, background, extended, experimentalSettings, hideTabBar, translationProvider, disableStorySwipe, observedActivity, readDates, enabledChatOptions, historyEnabled, botNotice, stickerSize, classicAppearance, showStoryRepost, enabledMenuOptions, swipeChoice -> (ItemListPresentationData, [KyoSettingsEntry]) in
        let listPresentationData = ItemListPresentationData(presentationData)
        var entries: [KyoSettingsEntry] = [.background(background), .backgroundDescription, .extended(extended), .extendedDescription, .localTranscription(experimentalSettings.localTranscription), .localTranscriptionDescription, .foldersAtBottom(experimentalSettings.foldersTabAtBottom), .hideTabBar(hideTabBar), .disableStorySwipe(disableStorySwipe), .translation(.telegram, translationProvider == .telegram), .translation(.google, translationProvider == .google)]
        if #available(iOS 18.0, *) {
            entries.append(.translation(.system, translationProvider == .system))
        }
        entries.append(.translationDescription)
        entries.append(.observedActivity(observedActivity))
        entries.append(.observedActivityDescription)
        entries.append(.readDates(readDates))
        entries.append(.readDatesDescription)
        entries.append(.mediaSettings)
        entries.append(.activityPrivacy)
        entries.append(.localArchivePreview)
        entries.append(.localSendActivity)
        entries.append(.chatListPreferences)
        entries.append(.profilePreferences)
        entries.append(.powerPreferences)
        entries.append(.botNotice(botNotice))
        entries.append(.classicAppearance(classicAppearance))
        if #available(iOS 26.0, *) {
            entries.append(.disableNativeGlass(experimentalSettings.fakeGlass))
        }
        entries.append(.showStoryRepost(showStoryRepost))
        entries.append(.localFolders)
        entries.append(.previewCache)
        entries.append(.chatEffects)
        entries.append(.touchSounds)
        entries.append(.appearancePresets)
        entries.append(.localAppearanceThemes)
        if canChangeAppIcon { entries.append(.appIcon) }
        entries.append(.localHistory(historyEnabled))
        entries.append(.localHistoryDescription)
        if historyEnabled {
            entries.append(.localHistoryLink)
        }
        entries.append(contentsOf: KyoChatOption.allCases.filter { $0 != .fadeDeletedHistory || historyEnabled }.map { .chatOption($0, enabledChatOptions.contains($0)) })
        entries.append(.quickRepliesLink)
        entries.append(.autoReply)
        entries.append(contentsOf: KyoMessageMenuOption.allCases.map { .messageMenuOption($0, enabledMenuOptions.contains($0)) })
        entries.append(contentsOf: KyoMessageSwipeChoice.allCases.map { .messageSwipeChoice($0, $0 == swipeChoice) })
        entries.append(contentsOf: KyoStickerSize.allCases.map { .stickerSize($0, $0 == stickerSize) })
        return (listPresentationData, entries)
    }
    let version = KyoSettingsSearch.versionLine(Bundle.main.infoDictionary)
    let liveRefresh = kyoSettingsLiveRefreshSignal()

    func statusOn(_ language: KyoSettingsLanguage) -> String {
        language.text("Settings.StatusOn", "On", "Вкл.")
    }

    func statusOff(_ language: KyoSettingsLanguage) -> String {
        language.text("Settings.StatusOff", "Off", "Выкл.")
    }

    func groupBadge(for group: KyoSettingsGroup, language: KyoSettingsLanguage) -> String {
        switch group {
        case .privacy:
            return KyoPrivacySettings(accountId: chatAccountId).ghostMode ? statusOn(language) : ""
        case .media:
            return mediaSettings.appleMusicPlayerUI ? "Apple Music" : ""
        case .chats:
            return KyoAutoReplyStore.shared.isEnabled(accountId: archiveAccountId) ? statusOn(language) : ""
        default:
            return ""
        }
    }

    func entryStatus(for entry: KyoSettingsEntry, language: KyoSettingsLanguage, strings: PresentationStrings) -> String {
        switch entry {
        case .activityPrivacy:
            return KyoPrivacySettings(accountId: chatAccountId).ghostMode ? statusOn(language) : statusOff(language)
        case .autoReply:
            return KyoAutoReplyStore.shared.isEnabled(accountId: archiveAccountId) ? statusOn(language) : statusOff(language)
        case .quickRepliesLink:
            let count = KyoQuickReplies().phrases(accountId: archiveAccountId).count
            return count > 0 ? String(count) : ""
        case .touchSounds:
            let choice = KyoTouchSoundPreferences().choice(accountId: archiveAccountId)
            return kyoTouchSoundTitle(choice, language: language)
        case .localAppearanceThemes:
            switch KyoAppearancePreferences().options.preset {
            case .native: return "Telegram"
            case .iMessage: return "iMessage"
            case .chatGPT: return "ChatGPT"
            case .harbor: return "Harbor"
            case .meadow: return "Meadow"
            case .graphite: return "Graphite"
            case .ember: return "Ember"
            }
        case .chatEffects:
            let prefs = KyoChatEffectsPreferences()
            let count = KyoChatEffect.allCases.filter { prefs.isEnabled($0, accountId: archiveAccountId) }.count
            let hasGlass = prefs.inlineButtonGlass(accountId: archiveAccountId) != .stock
            let total = count + (hasGlass ? 1 : 0)
            return total > 0 ? String(total) : statusOff(language)
        case .appIcon:
            let selected = KyoAppIcon.selected(alternateName: context.sharedContext.applicationBindings.getAlternateIconName()) ?? .classic
            return strings.kyoAppIconTitle(selected.variantName)
        case .powerPreferences:
            let prefs = KyoPowerPreferences()
            let count = KyoPowerOption.allCases.filter { prefs[$0] }.count
            if count == 0 { return statusOff(language) }
            if count == 1 && prefs[.cap60] { return "60 FPS" }
            return String(count)
        case .previewCache:
            switch KyoPreviewCachePreferences().interval(accountId: archiveAccountId) {
            case .off: return statusOff(language)
            case .weekly: return language.text("Settings.StatusWeekly", "Weekly", "Раз в неделю")
            case .monthly: return language.text("Settings.StatusMonthly", "30 Days", "30 дней")
            }
        case .localFolders:
            let count = KyoLocalFolders().folders(accountId: archiveAccountId).count
            return count > 0 ? String(count) : ""
        case .chatListPreferences:
            let prefs = KyoChatListPreferences()
            let count = KyoChatListOption.allCases.filter { prefs[$0] }.count
            return count > 0 ? String(count) : ""
        default:
            return ""
        }
    }

    // Pages share the live setting values; each page presents from its own controller.
    func makeController(for group: KyoSettingsGroup?) -> ViewController {
        weak var owner: ItemListController?
        func push(_ next: @autoclosure () -> ViewController) {
            guard let owner else { return }
            owner.view.endEditing(true)
            owner.push(next())
        }
        let update: (Int, Bool) -> Void = { item, value in
            kyoPlayConfiguredTouchSound(context: context)
            if item == 12 {
                push(kyoMediaSettingsController(context: context))
            } else if item == 660 {
                mediaSettings.appleMusicPlayerUI = value
                musicState.set(KyoMusicSettingsSnapshot(settings: mediaSettings))
            } else if item == 661 {
                mediaSettings.appleMusicLyricsEnabled = value
                musicState.set(KyoMusicSettingsSnapshot(settings: mediaSettings))
            } else if item == 662 {
                mediaSettings.appleMusicLyricsWordEmulation = value
                musicState.set(KyoMusicSettingsSnapshot(settings: mediaSettings))
            } else if item == 663 {
                mediaSettings.appleMusicAutoArtwork = value
                musicState.set(KyoMusicSettingsSnapshot(settings: mediaSettings))
            } else if item == 664 {
                mediaSettings.keepAudioPlayingInBackground = value
                musicState.set(KyoMusicSettingsSnapshot(settings: mediaSettings))
            } else if item == 665 {
                mediaSettings.fullScreenMusicPlayer = value
                musicState.set(KyoMusicSettingsSnapshot(settings: mediaSettings))
            } else if item == 180 {
                push(kyoPrivacySettingsController(context: context))
            } else if item == 181 {
                if let owner {
                    owner.view.endEditing(true)
                    kyoPickLocalArchive(context: context, parent: owner)
                }
            } else if item == 182 {
                push(kyoLocalSendActivityController(context: context))
            } else if item == KyoSettingsEntry.appIcon.stableId {
                push(kyoAppIconController(context: context))
            } else if item == 546 {
                push(kyoAppearancePreferencesController(context: context))
            } else if item == KyoSettingsEntry.touchSounds.stableId {
                push(kyoTouchSoundController(context: context))
            } else if item == 540 {
                push(kyoChatEffectsPreferencesController(context: context))
            } else if item == 541 {
                push(kyoAppearancePresetController(context: context))
            } else if item == 518 {
                push(kyoPreviewCachePreferencesController(context: context))
            } else if item == 517 {
                push(kyoLocalFoldersController(context: context))
            } else if item == 516 {
                settings.showStoryRepostAction = value
                showStoryRepost.set(value)
            } else if item == 515 {
                let _ = updateExperimentalUISettingsInteractively(accountManager: context.sharedContext.accountManager, { current in
                    var current = current
                    current.fakeGlass = value
                    return current
                }).startStandalone()
            } else if item == 514 {
                settings.classicSettingsAppearance = value
                classicAppearance.set(value)
            } else if item == 513 {
                KyoBotNoticePreferences.shared.setEnabled(value, accountId: botNoticeAccountId)
                botNotice.set(value)
            } else if item == 512 {
                push(kyoPowerPreferencesController(context: context))
            } else if item == 511 {
                push(kyoProfilePreferencesController(context: context))
            } else if item == 510 {
                push(kyoChatListPreferencesController(context: context))
            } else if item == 519 {
                KyoLocalMessageHistory.shared.setEnabled(value, accountId: archiveAccountId)
                historyEnabled.set(value)
            } else if item == 521 {
                push(kyoLocalHistoryController(context: context))
            } else if item == 635 {
                push(kyoQuickRepliesController(context: context))
            } else if item == 636 {
                push(kyoAutoReplyController(context: context))
            } else if let menuOption = KyoMessageMenuOption(rawValue: item) {
                chatOptions.setMenuPreference(menuOption, enabled: value, accountId: chatAccountId)
                enabledMenuOptions.set(chatOptions.enabledMenuOptions(accountId: chatAccountId))
            } else if let choice = KyoMessageSwipeChoice(rawValue: item) {
                chatOptions.setSwipeChoice(choice, accountId: chatAccountId)
                swipeChoice.set(choice)
            } else if let size = KyoStickerSize(rawValue: item) {
                chatOptions.setStickerSize(size, accountId: chatAccountId)
                stickerSize.set(size)
            } else if let option = KyoChatOption(rawValue: item) {
                chatOptions.set(option, enabled: value, accountId: chatAccountId)
                enabledChatOptions.set(chatOptions.enabledOptions(accountId: chatAccountId))
            } else if item == 1 {
                settings.backgroundNotifications = value
                background.set(value)
                if !value {
                    settings.extendedBackgroundNotifications = false
                    extended.set(false)
                    if #available(iOS 16.2, *) {
                        Task {
                            for activity in Activity<KyoLiveActivity>.activities {
                                await activity.end(nil, dismissalPolicy: .immediate)
                            }
                        }
                    }
                }
            } else if item == 2 {
                settings.extendedBackgroundNotifications = value
                extended.set(value)
                if #available(iOS 16.2, *) {
                    if value && settings.backgroundNotifications {
                        ensureKyoLiveActivity()
                    } else if !value {
                        Task {
                            for activity in Activity<KyoLiveActivity>.activities {
                                await activity.end(nil, dismissalPolicy: .immediate)
                            }
                        }
                    }
                }
            } else if item == 11 {
                settings.setSaveReadDates(value, accountId: context.account.peerId.toInt64())
                readDates.set(value)
            } else if item == 10 {
                settings.setSaveObservedActivity(value, accountId: context.account.peerId.toInt64())
                observedActivity.set(value)
            } else if item == 9 {
                settings.disableStorySwipe = value
                disableStorySwipe.set(value)
            } else if item == 6 || item == 7 || item == 8 {
                let provider: KyoTranslationProvider = item == 6 ? .telegram : (item == 7 ? .google : .system)
                settings.translationProvider = provider
                translationProvider.set(provider)
            } else if item == 5 {
                settings.hideTabBar = value
                hideTabBar.set(value)
            } else if item == 3 || item == 4 {
                let _ = updateExperimentalUISettingsInteractively(accountManager: context.sharedContext.accountManager, { current in
                    var current = current
                    if item == 3 {
                        current.localTranscription = value
                    } else {
                        current.foldersTabAtBottom = value
                    }
                    return current
                }).startStandalone()
            }
        }

        var tapCount = 0
        let query = ValuePromise("", ignoreRepeated: true)
        let actions = KyoSettingsScreenActions(
            update: update,
            search: { query.set($0) },
            openGroup: { destination in
                kyoPlayConfiguredTouchSound(context: context)
                switch destination {
                case .profiles: push(kyoProfilePreferencesController(context: context))
                case .folders: push(kyoLocalFoldersController(context: context))
                default: push(makeController(for: destination))
                }
            },
            endEditing: { owner?.view.endEditing(true) },
            reduceMotion: { context.sharedContext.currentPresentationData.with { $0.reduceMotion } },
            tapHero: {
                tapCount += 1
                if tapCount == 10 {
                    tapCount = 0
                    push(kyoDevSettingsController(context: context))
                }
            },
            groupBadge: { group, language in
                groupBadge(for: group, language: language)
            },
            entryStatus: { entry, language in
                let strings = context.sharedContext.currentPresentationData.with { $0.strings }
                return entryStatus(for: entry, language: language, strings: strings)
            }
        )
        let state = combineLatest(rows, query.get(), kyoSettingsContentSize(), musicState.get(), liveRefresh)
        |> deliverOnMainQueue
        |> map { base, query, contentSize, _, _ -> (ItemListControllerState, (ItemListNodeState, KyoSettingsScreenActions)) in
            let (presentationData, baseRows) = base
            let music = KyoMusicSettingsSnapshot(settings: mediaSettings)
            var availableRows = baseRows
            availableRows.append(contentsOf: [
                .appleMusicPlayerUI(music.appleMusicPlayerUI),
                .appleMusicLyricsEnabled(music.appleMusicLyricsEnabled),
                .appleMusicLyricsWordEmulation(music.appleMusicLyricsWordEmulation),
                .appleMusicAutoArtwork(music.appleMusicAutoArtwork),
                .keepAudioInBackground(music.keepAudioInBackground),
                .fullScreenMusic(music.fullScreenMusic)
            ])
            let language = KyoSettingsLanguage(strings: presentationData.strings)
            let title = group?.title.display(language) ?? kyoSettingsTitle(language: language)
            let controllerState = ItemListControllerState(
                presentationData: presentationData,
                title: .text(title),
                leftNavigationButton: nil,
                rightNavigationButton: nil,
                backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
            )
            let entries = KyoSettingsScreenEntry.build(rows: availableRows, query: query, group: group, version: version, contentSize: contentSize, language: language)
            return (controllerState, (ItemListNodeState(presentationData: presentationData, entries: entries, style: .blocks, animateChanges: false), actions))
        }
        let controller = ItemListController(context: context, state: state)
        owner = controller
        return controller
    }

    return makeController(for: nil)
}

private enum KyoDevEntry: ItemListNodeEntry {
    case standalone(Bool)
    case shared(Bool)
    case description

    var section: ItemListSectionId { return 0 }
    var stableId: Int {
        switch self { case .shared: return 0; case .standalone: return 1; case .description: return 2 }
    }
    static func <(lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }
    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let select = arguments as! (KyoStorageModeRequest) -> Void
        switch self {
        // KyoGram presents app-private .standalone storage as "Limited" (no App Group extensions)
        // and App Group-backed .shared storage as "Standalone" (full feature parity).
        case let .standalone(selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Settings.Limited", "Limited", "Ограниченный режим"), style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { select(.standalone) })
        case let .shared(selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Settings.Standalone", "Standalone", "Автономный режим"), style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { select(.shared) })
        case .description:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Settings.EachModeKeepsASeparateCopy", "Each mode keeps a separate copy. Restart KyoGram to switch.", "В каждом режиме хранится отдельная копия данных. Чтобы переключиться, перезапустите KyoGram.")), sectionId: self.section)
        }
    }
}

private func kyoDevSettingsController(context: AccountContext) -> ViewController {
    var present: ((ViewController) -> Void)?
    let select: (KyoStorageModeRequest) -> Void = { mode in
        let strings = context.sharedContext.currentPresentationData.with { $0 }.strings
        let language = KyoSettingsLanguage(strings: strings)
        let settings = KyoSettings()
        settings.storageModeRequest = mode
        guard settings.synchronize() else {
            present?(textAlertController(context: context, title: language.text("Settings.DevSettings", "Dev Settings", "Настройки разработчика"), text: language.text("Settings.TheStorageRequestCouldNotBe", "The storage request could not be saved.", "Не удалось сохранить выбранный режим хранения."), actions: [TextAlertAction(type: .defaultAction, title: strings.Common_OK, action: {})]))
            return
        }
        present?(textAlertController(context: context, title: language.text("Settings.DevSettings", "Dev Settings", "Настройки разработчика"), text: language.text("Settings.RestartKyogramToApply", "Restart KyoGram to apply.", "Перезапустите KyoGram, чтобы применить изменения."), actions: [TextAlertAction(type: .defaultAction, title: strings.Common_OK, action: {})]))
    }
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    let currentMode = support.flatMap { try? KyoStartupStorage.currentMode(applicationSupportURL: $0) }
    let state = context.sharedContext.presentationData
    |> map { presentationData -> (ItemListControllerState, (ItemListNodeState, (KyoStorageModeRequest) -> Void)) in
        let listData = ItemListPresentationData(presentationData)
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        return (ItemListControllerState(presentationData: listData, title: .text(language.text("Settings.DevSettings", "Dev Settings", "Настройки разработчика")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)), (ItemListNodeState(presentationData: listData, entries: [KyoDevEntry.shared(currentMode == .shared), .standalone(currentMode == .standalone), .description], style: .blocks), select))
    }
    let controller = ItemListController(context: context, state: state)
    present = { [weak controller] alert in controller?.present(alert, in: .window(.root)) }
    return controller
}
