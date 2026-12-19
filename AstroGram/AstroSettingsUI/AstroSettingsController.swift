import Foundation
import AccountContext
import ActivityKit
import AstroLiveActivity
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData
import TelegramUIPreferences

public let astroSettingsTitle = "AstroGram Settings"

func astroSettingsSystemStyle() -> ItemListSystemStyle {
    return AstroSettings().classicSettingsAppearance ? .legacy : .glass
}

private enum AstroSettingsEntry: ItemListNodeEntry {
    case background(Bool)
    case backgroundDescription
    case extended(Bool)
    case extendedDescription
    case localTranscription(Bool)
    case localTranscriptionDescription
    case foldersAtBottom(Bool)
    case hideTabBar(Bool)
    case disableStorySwipe(Bool)
    case observedActivity(Bool)
    case observedActivityDescription
    case readDates(Bool)
    case readDatesDescription
    case activityPrivacy
    case chatOption(AstroChatOption, Bool)
    case localHistory(Bool)
    case localHistoryDescription
    case localHistoryLink
    case quickRepliesLink
    case stickerSize(AstroStickerSize, Bool)
    case localArchivePreview
    case messageMenuOption(AstroMessageMenuOption, Bool)
    case localSendActivity
    case messageSwipeChoice(AstroMessageSwipeChoice, Bool)
    case translation(AstroTranslationProvider, Bool)
    case translationDescription
    case mediaSettings
    case chatListPreferences
    case profilePreferences
    case powerPreferences
    case botNotice(Bool)
    case classicAppearance(Bool)
    case disableNativeGlass(Bool)
    case showStoryRepost(Bool)
    case localFolders
    case previewCache
    case chatEffects
    case appearancePresets
    case localAppearanceThemes

    var section: ItemListSectionId {
        return 0
    }
    var stableId: Int {
        switch self { case .background: return 1; case .backgroundDescription: return 2; case .extended: return 3; case .extendedDescription: return 4; case .localTranscription: return 5; case .localTranscriptionDescription: return 6; case .foldersAtBottom: return 7; case .hideTabBar: return 8; case .disableStorySwipe: return 9; case .translation(.telegram, _): return 10; case .translation(.google, _): return 11; case .translation(.system, _): return 12; case .translationDescription: return 13; case .observedActivity: return 14; case .observedActivityDescription: return 15; case .readDates: return 16; case .readDatesDescription: return 17; case .mediaSettings: return 18; case .activityPrivacy: return 180; case .chatListPreferences: return 510; case .profilePreferences: return 511; case let .chatOption(option, _): return option.rawValue; case .localHistory: return 519; case .localHistoryDescription: return 520; case .localHistoryLink: return 521; case .powerPreferences: return 512; case .botNotice: return 513; case let .stickerSize(value, _): return value.rawValue; case .classicAppearance: return 514; case .disableNativeGlass: return 515; case .showStoryRepost: return 516; case .localArchivePreview: return 181; case .localFolders: return 517; case let .messageMenuOption(option, _): return option.rawValue; case .quickRepliesLink: return 635; case .localSendActivity: return 182; case let .messageSwipeChoice(choice, _): return choice.rawValue; case .previewCache: return 518; case .chatEffects: return 540; case .appearancePresets: return 541; case .localAppearanceThemes: return 546 }
    }
    static func <(lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }
    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let update = arguments as! (Int, Bool) -> Void
        switch self {
        case .mediaSettings:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Camera & Calls", label: "", sectionId: self.section, style: .blocks, action: { update(12, true) })
        case .activityPrivacy:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Activity Privacy", label: "", sectionId: self.section, style: .blocks, action: { update(180, true) })
        case .localAppearanceThemes:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "AstroGram Appearance", label: "", sectionId: self.section, style: .blocks, action: { update(546, true) })
        case .chatEffects:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Chat Effects", label: "", sectionId: self.section, style: .blocks, action: { update(540, true) })
        case .appearancePresets:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Appearance Presets", label: "", sectionId: self.section, style: .blocks, action: { update(541, true) })
        case .previewCache:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Automatic Preview Cache Cleanup", label: "", sectionId: self.section, style: .blocks, action: { update(518, true) })
        case .localFolders:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Local and Smart Folders", label: "", sectionId: self.section, style: .blocks, action: { update(517, true) })
        case let .classicAppearance(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Classic Astro Settings Appearance", text: "Reopen settings to apply its classic controls.", value: enabled, sectionId: self.section, style: .blocks, updated: { update(514, $0) })
        case let .disableNativeGlass(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Use Classic Glass Instead of Liquid Glass", text: "Reopen screens or restart the app to refresh existing controls.", value: enabled, sectionId: self.section, style: .blocks, updated: { update(515, $0) })
        case let .showStoryRepost(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Show Repost to Story in Share Sheet", value: enabled, sectionId: self.section, style: .blocks, updated: { update(516, $0) })
        case let .botNotice(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Warn on Opening Bot Chats", value: enabled, sectionId: self.section, style: .blocks, updated: { update(513, $0) })
        case .powerPreferences:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Power and Animation", label: "", sectionId: self.section, style: .blocks, action: { update(512, true) })
        case .profilePreferences:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Profile Information", label: "", sectionId: self.section, style: .blocks, action: { update(511, true) })
        case .chatListPreferences:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Chat List and Stories", label: "", sectionId: self.section, style: .blocks, action: { update(510, true) })
        case let .messageSwipeChoice(choice, selected):
            let title: String
            switch choice {
            case .reply: title = "Swipe a Message Bubble: Reply"
            case .off: title = "Swipe a Message Bubble: Off"
            case .select: title = "Swipe a Message Bubble: Select"
            case .menu: title = "Swipe a Message Bubble: Show Menu"
            case .reaction: title = "Swipe a Message Bubble: Thumbs Up"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(choice.rawValue, true) })
        case let .messageMenuOption(option, enabled):
            let title: String
            switch option {
            case .hideReply: title = "Message Menu: Hide Reply"
            case .hidePins: title = "Message Menu: Hide Pin and Unpin"
            case .hideReport: title = "Message Menu: Hide Report"
            case .hideAuthorBlock: title = "Message Menu: Hide Block Author"
            case .hideSaveToFiles: title = "Message Menu: Hide Save to Files"
            case .hideThread: title = "Message Menu: Hide Thread"
            case .showLimitedJSON: title = "Message Menu: Offer Limited Text JSON"
            }
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, value: enabled, sectionId: self.section, style: .blocks, updated: { update(option.rawValue, $0) })
        case let .stickerSize(size, selected):
            let title: String
            switch size {
            case .compact: title = "Compact Stickers"
            case .regular: title = "Standard Sticker Size"
            case .large: title = "Large Stickers"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(size.rawValue, true) })
        case let .localHistory(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Keep Local Message History", value: enabled, sectionId: self.section, style: .blocks, updated: { update(519, $0) })
        case .localHistoryDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Keep recent edits and deletions of ordinary text already visible on this device. No protected chats or media. Limited to 7 days and 128 entries; disabling clears this account's archive."), sectionId: self.section)
        case .quickRepliesLink:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Quick Replies", label: "", sectionId: self.section, style: .blocks, action: { update(635, true) })
        case .localHistoryLink:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Local Message History", label: "", sectionId: self.section, style: .blocks, action: { update(521, true) })
        case let .chatOption(option, enabled):
            let title: String
            switch option {
            case .fadeDeletedHistory: title = "Dim Deleted Text in Local History"
            case .repeatTextInComposer: title = "Offer Repeat Text in the Message Menu"
            case .confirmStickers: title = "Confirm Before Sending Stickers"
            case .confirmGIFs: title = "Confirm Before Sending GIFs"
            case .hideGreetingSticker: title = "Hide Greeting Stickers"
            case .hideSponsoredMessages: title = "Hide Sponsored Messages"
            case .doubleTapToEditOwnText: title = "Double-Tap My Text Messages to Edit"
            case .hideReactionChips: title = "Hide Reaction Chips on Messages"
            case .hideRecordingButton: title = "Hide the Recording Button"
            case .hideSendAsButton: title = "Hide Send As for My Account"
            case .wideChannelPosts: title = "Expand Channel Posts to Available Width"
            case .hideSubscriberChannelButton: title = "Hide Channel Subscriber Bar"
            case .disableNextChannel: title = "Don't Swipe to the Next Channel"
            case .disableNextTopic: title = "Don't Swipe to the Next Topic"
            case .timestampSeconds: title = "Show Seconds in Message Times"
            case .hideStickerTimes: title = "Hide the Time on Stickers"
            case .defaultEmojiTab: title = "Open the Emoji Tab by Default"
            case .unicodeEmojiFirst: title = "Put Standard Emoji First"
            case .exactViewCounts: title = "Show Exact Post View Counts"
            case .pollResultPreview: title = "Offer Preview of Available Poll Results"
            }
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, value: enabled, sectionId: self.section, style: .blocks, updated: { update(option.rawValue, $0) })
        case .localArchivePreview:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Open Local Archive Preview", label: "", sectionId: self.section, style: .blocks, action: { update(181, true) })
        case .localSendActivity:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "My Local Activity", label: "", sectionId: self.section, style: .blocks, action: { update(182, true) })
        case let .observedActivity(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Save Observed Activity", value: enabled, sectionId: self.section, style: .blocks, updated: { update(10, $0) })
        case .observedActivityDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Remember when a person was observed online on this account. A ~ marks an approximate time. Telegram may not provide an online status."), sectionId: self.section)
        case let .readDates(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Save Read Dates", value: enabled, sectionId: self.section, style: .blocks, updated: { update(11, $0) })
        case .readDatesDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Remember exact read dates for this account returned by Telegram when you view message details. Dates unavailable from Telegram cannot be recovered."), sectionId: self.section)
        case let .background(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Background Notifications", value: enabled, sectionId: self.section, style: .blocks, updated: { update(1, $0) })
        case .backgroundDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Receive notifications in the background when standard push notifications are unavailable. Delivery depends on iOS limitations."), sectionId: self.section)
        case let .extended(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Extended Background Activity", value: enabled, sectionId: self.section, style: .blocks, updated: { update(2, $0) })
        case .extendedDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Plays silent audio in the background and shows a Live Activity. May increase battery use and interfere with audio. Requires Background Notifications."), sectionId: self.section)
        case let .localTranscription(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Apple Voice Transcription", value: enabled, sectionId: self.section, style: .blocks, updated: { update(3, $0) })
        case .localTranscriptionDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Apple may receive selected voice messages to transcribe them."), sectionId: self.section)
        case let .foldersAtBottom(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Folders at Bottom", value: enabled, sectionId: self.section, style: .blocks, updated: { update(4, $0) })
        case let .hideTabBar(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Hide Bottom Navigation", value: enabled, sectionId: self.section, style: .blocks, updated: { update(5, $0) })
        case let .disableStorySwipe(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Disable Swipe to Open Story Camera", value: enabled, sectionId: self.section, style: .blocks, updated: { update(9, $0) })
        case let .translation(provider, selected):
            let title: String
            let action: Int
            switch provider {
            case .telegram: title = "Translate with Telegram"; action = 6
            case .google: title = "Translate with Google"; action = 7
            case .system: title = "Translate with iOS"; action = 8
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(action, true) })
        case .translationDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Telegram and Google receive the text you choose to translate. System translation depends on iOS and language availability."), sectionId: self.section)
        }
    }
}

public func astroLocalRouteController(_ route: AstroLocalRoute, context: AccountContext) -> ViewController {
    switch route {
    case .settings: return astroSettingsController(context: context)
    case .chatList: return astroChatListPreferencesController(context: context)
    case .profile: return astroProfilePreferencesController(context: context)
    case .power: return astroPowerPreferencesController(context: context)
    case .history:
        guard AstroLocalMessageHistory.shared.isEnabled(accountId: context.account.id.int64) else {
            return astroSettingsController(context: context)
        }
        return astroLocalHistoryController(context: context)
    }
}

public func astroSettingsController(context: AccountContext) -> ViewController {
    let settings = AstroSettings()
    let chatOptions = AstroChatOptions()
    let chatAccountId = context.account.peerId.toInt64()
    let archiveAccountId = context.account.id.int64
    let swipeChoice = ValuePromise(chatOptions.swipeChoice(accountId: chatAccountId), ignoreRepeated: true)
    let enabledMenuOptions = ValuePromise(chatOptions.enabledMenuOptions(accountId: chatAccountId), ignoreRepeated: true)
    let stickerSize = ValuePromise(chatOptions.stickerSize(accountId: chatAccountId), ignoreRepeated: true)
    let historyEnabled = ValuePromise(AstroLocalMessageHistory.shared.isEnabled(accountId: archiveAccountId), ignoreRepeated: true)
    var openLocalHistory: (() -> Void)?
    var openQuickReplies: (() -> Void)?
    let enabledChatOptions = ValuePromise(chatOptions.enabledOptions(accountId: chatAccountId), ignoreRepeated: true)
    let background = ValuePromise(settings.backgroundNotifications, ignoreRepeated: true)
    let extended = ValuePromise(settings.extendedBackgroundNotifications, ignoreRepeated: true)
    let hideTabBar = ValuePromise(settings.hideTabBar, ignoreRepeated: true)
    let disableStorySwipe = ValuePromise(settings.disableStorySwipe, ignoreRepeated: true)
    let observedActivity = ValuePromise(settings.saveObservedActivity(accountId: context.account.peerId.toInt64()), ignoreRepeated: true)
    let readDates = ValuePromise(settings.saveReadDates(accountId: context.account.peerId.toInt64()), ignoreRepeated: true)
    let translationProvider = ValuePromise(settings.translationProvider, ignoreRepeated: true)
    var openMediaSettings: (() -> Void)?
    var openActivityPrivacy: (() -> Void)?
    var openChatListPreferences: (() -> Void)?
    var openProfilePreferences: (() -> Void)?
    var openPowerPreferences: (() -> Void)?
    var openLocalFolders: (() -> Void)?
    var openPreviewCache: (() -> Void)?
    var openChatEffects: (() -> Void)?
    var openAppearancePresets: (() -> Void)?
    var openAppearance: (() -> Void)?
    let botNoticeAccountId = context.account.peerId.toInt64()
    let botNotice = ValuePromise(AstroBotNoticePreferences.shared.isEnabled(accountId: botNoticeAccountId), ignoreRepeated: true)
    let classicAppearance = ValuePromise(settings.classicSettingsAppearance, ignoreRepeated: true)
    let showStoryRepost = ValuePromise(settings.showStoryRepostAction, ignoreRepeated: true)
    var openLocalArchivePreview: (() -> Void)?
    var openLocalSendActivity: (() -> Void)?
    let update: (Int, Bool) -> Void = { item, value in
        if item == 12 {
            openMediaSettings?()
        } else if item == 180 {
            openActivityPrivacy?()
        } else if item == 181 {
            openLocalArchivePreview?()
        } else if item == 182 {
            openLocalSendActivity?()
        } else if item == 546 {
            openAppearance?()
        } else if item == 540 {
            openChatEffects?()
        } else if item == 541 {
            openAppearancePresets?()
        } else if item == 518 {
            openPreviewCache?()
        } else if item == 517 {
            openLocalFolders?()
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
            AstroBotNoticePreferences.shared.setEnabled(value, accountId: botNoticeAccountId)
            botNotice.set(value)
        } else if item == 512 {
            openPowerPreferences?()
        } else if item == 511 {
            openProfilePreferences?()
        } else if item == 510 {
            openChatListPreferences?()
        } else if item == 519 {
            AstroLocalMessageHistory.shared.setEnabled(value, accountId: archiveAccountId)
            historyEnabled.set(value)
        } else if item == 521 {
            openLocalHistory?()
        } else if item == 635 {
            openQuickReplies?()
        } else if let menuOption = AstroMessageMenuOption(rawValue: item) {
            chatOptions.setMenuPreference(menuOption, enabled: value, accountId: chatAccountId)
            enabledMenuOptions.set(chatOptions.enabledMenuOptions(accountId: chatAccountId))
        } else if let choice = AstroMessageSwipeChoice(rawValue: item) {
            chatOptions.setSwipeChoice(choice, accountId: chatAccountId)
            swipeChoice.set(choice)
        } else if let size = AstroStickerSize(rawValue: item) {
            chatOptions.setStickerSize(size, accountId: chatAccountId)
            stickerSize.set(size)
        } else if let option = AstroChatOption(rawValue: item) {
            chatOptions.set(option, enabled: value, accountId: chatAccountId)
            enabledChatOptions.set(chatOptions.enabledOptions(accountId: chatAccountId))
        } else if item == 1 {
            settings.backgroundNotifications = value
            background.set(value)
        } else if item == 11 {
            settings.setSaveReadDates(value, accountId: context.account.peerId.toInt64())
            readDates.set(value)
        } else if item == 10 {
            settings.setSaveObservedActivity(value, accountId: context.account.peerId.toInt64())
            observedActivity.set(value)
        } else if item == 9 {
            settings.disableStorySwipe = value
            disableStorySwipe.set(value)
        } else if item >= 6 {
            let provider: AstroTranslationProvider = item == 6 ? .telegram : (item == 7 ? .google : .system)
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
        } else {
            settings.extendedBackgroundNotifications = value
            extended.set(value)
            if #available(iOS 16.2, *) {
                if value {
                    ensureAstroLiveActivity()
                } else {
                    Task {
                        for activity in Activity<AstroLiveActivity>.activities {
                            await activity.end(nil, dismissalPolicy: .immediate)
                        }
                    }
                }
            }
        }
    }

    var tapCount = 0
    var openDevSettings: (() -> Void)?
    let header = AstroSettingsHeader(tapped: {
        tapCount += 1
        if tapCount == 10 {
            tapCount = 0
            openDevSettings?()
        }
    })
    let experimentalSettings = context.sharedContext.accountManager.sharedData(keys: [ApplicationSpecificSharedDataKeys.experimentalUISettings])
    |> map { data in
        data.entries[ApplicationSpecificSharedDataKeys.experimentalUISettings]?.get(ExperimentalUISettings.self) ?? .defaultSettings
    }
    let state = combineLatest(context.sharedContext.presentationData, background.get(), extended.get(), experimentalSettings, hideTabBar.get(), translationProvider.get(), disableStorySwipe.get(), observedActivity.get(), readDates.get(), enabledChatOptions.get(), historyEnabled.get(), botNotice.get(), stickerSize.get(), classicAppearance.get(), showStoryRepost.get(), enabledMenuOptions.get(), swipeChoice.get())
    |> map { presentationData, background, extended, experimentalSettings, hideTabBar, translationProvider, disableStorySwipe, observedActivity, readDates, enabledChatOptions, historyEnabled, botNotice, stickerSize, classicAppearance, showStoryRepost, enabledMenuOptions, swipeChoice -> (ItemListControllerState, (ItemListNodeState, (Int, Bool) -> Void)) in
        let listPresentationData = ItemListPresentationData(presentationData)
        let controllerState = ItemListControllerState(
            presentationData: listPresentationData,
            title: .text(astroSettingsTitle),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        var entries: [AstroSettingsEntry] = [.background(background), .backgroundDescription, .extended(extended), .extendedDescription, .localTranscription(experimentalSettings.localTranscription), .localTranscriptionDescription, .foldersAtBottom(experimentalSettings.foldersTabAtBottom), .hideTabBar(hideTabBar), .disableStorySwipe(disableStorySwipe), .translation(.telegram, translationProvider == .telegram), .translation(.google, translationProvider == .google)]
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
        entries.append(.appearancePresets)
        entries.append(.localAppearanceThemes)
        entries.append(.localHistory(historyEnabled))
        entries.append(.localHistoryDescription)
        if historyEnabled {
            entries.append(.localHistoryLink)
        }
        entries.append(contentsOf: AstroChatOption.allCases.filter { $0 != .fadeDeletedHistory || historyEnabled }.map { .chatOption($0, enabledChatOptions.contains($0)) })
        entries.append(.quickRepliesLink)
        entries.append(contentsOf: AstroMessageMenuOption.allCases.map { .messageMenuOption($0, enabledMenuOptions.contains($0)) })
        entries.append(contentsOf: AstroMessageSwipeChoice.allCases.map { .messageSwipeChoice($0, $0 == swipeChoice) })
        entries.append(contentsOf: AstroStickerSize.allCases.map { .stickerSize($0, $0 == stickerSize) })
        entries.sort()
        let listState = ItemListNodeState(
            presentationData: listPresentationData,
            entries: entries,
            style: .blocks,
            headerItem: header
        )
        return (controllerState, (listState, update))
    }
    let controller = ItemListController(context: context, state: state)
    openMediaSettings = { [weak controller] in
        controller?.push(astroMediaSettingsController(context: context))
    }
    openActivityPrivacy = { [weak controller] in
        controller?.push(astroPrivacySettingsController(context: context))
    }
    openPowerPreferences = { [weak controller] in
        controller?.push(astroPowerPreferencesController(context: context))
    }
    openAppearance = { [weak controller] in
        controller?.push(astroAppearancePreferencesController(context: context))
    }
    openChatEffects = { [weak controller] in
        controller?.push(astroChatEffectsPreferencesController(context: context))
    }
    openAppearancePresets = { [weak controller] in
        controller?.push(astroAppearancePresetController(context: context))
    }
    openPreviewCache = { [weak controller] in
        controller?.push(astroPreviewCachePreferencesController(context: context))
    }
    openLocalFolders = { [weak controller] in
        controller?.push(astroLocalFoldersController(context: context))
    }
    openProfilePreferences = { [weak controller] in
        controller?.push(astroProfilePreferencesController(context: context))
    }
    openChatListPreferences = { [weak controller] in
        controller?.push(astroChatListPreferencesController(context: context))
    }
    openLocalHistory = { [weak controller] in
        controller?.push(astroLocalHistoryController(context: context))
    }
    openLocalArchivePreview = { [weak controller] in
        guard let controller else { return }
        astroPickLocalArchive(context: context, parent: controller)
    }
    openQuickReplies = { [weak controller] in
        controller?.push(astroQuickRepliesController(context: context))
    }
    openLocalSendActivity = { [weak controller] in
        controller?.push(astroLocalSendActivityController(context: context))
    }
    openDevSettings = { [weak controller] in
        controller?.push(astroDevSettingsController(context: context))
    }
    return controller
}

private enum AstroDevEntry: ItemListNodeEntry {
    case standalone(Bool)
    case shared(Bool)
    case description

    var section: ItemListSectionId { return 0 }
    var stableId: Int {
        switch self { case .shared: return 0; case .standalone: return 1; case .description: return 2 }
    }
    static func <(lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }
    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let select = arguments as! (AstroStorageModeRequest) -> Void
        switch self {
        case let .standalone(selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Limited", style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { select(.standalone) })
        case let .shared(selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Standalone", style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { select(.shared) })
        case .description:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Each mode keeps a separate copy. Restart AstroGram to switch."), sectionId: self.section)
        }
    }
}

private func astroDevSettingsController(context: AccountContext) -> ViewController {
    var present: ((ViewController) -> Void)?
    let select: (AstroStorageModeRequest) -> Void = { mode in
        let settings = AstroSettings()
        settings.storageModeRequest = mode
        guard settings.synchronize() else {
            present?(textAlertController(context: context, title: "Dev Settings", text: "The storage request could not be saved.", actions: [TextAlertAction(type: .defaultAction, title: "OK", action: {})]))
            return
        }
        present?(textAlertController(context: context, title: "Dev Settings", text: "Restart AstroGram to apply.", actions: [TextAlertAction(type: .defaultAction, title: "OK", action: {})]))
    }
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    let currentMode = support.flatMap { try? AstroStartupStorage.currentMode(applicationSupportURL: $0) }
    let state = context.sharedContext.presentationData
    |> map { presentationData -> (ItemListControllerState, (ItemListNodeState, (AstroStorageModeRequest) -> Void)) in
        let listData = ItemListPresentationData(presentationData)
        return (ItemListControllerState(presentationData: listData, title: .text("Dev Settings"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)), (ItemListNodeState(presentationData: listData, entries: [AstroDevEntry.shared(currentMode == .shared), .standalone(currentMode == .standalone), .description], style: .blocks), select))
    }
    let controller = ItemListController(context: context, state: state)
    present = { [weak controller] alert in controller?.present(alert, in: .window(.root)) }
    return controller
}
