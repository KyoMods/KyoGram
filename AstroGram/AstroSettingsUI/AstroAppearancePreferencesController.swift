import UIKit
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private enum AstroAppearanceChoice: Equatable {
    case profile(AstroAppearanceProfile)
    case preset(AstroAppearancePalettePreset)
    case accent(AstroAppearanceAccent)
    case bubbles(AstroAppearanceBubbleShape)
    case senders(AstroAppearanceSenderColors)
    case reset
}

private enum AstroAppearanceEntry: ItemListNodeEntry {
    case header(Int, String)
    case choice(Int, Int, AstroAppearanceChoice, String, Bool)
    case info(Int, String)
    case reset(String)

    var section: ItemListSectionId {
        switch self {
        case let .header(section, _), let .choice(section, _, _, _, _), let .info(section, _):
            return Int32(section)
        case .reset:
            return 4
        }
    }

    var stableId: Int {
        switch self {
        case let .header(section, _): return section * 100
        case let .choice(section, index, _, _, _): return section * 100 + index + 1
        case let .info(section, _): return section * 100 + 99
        case .reset: return 400
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let select = arguments as! (AstroAppearanceChoice) -> Void
        switch self {
        case let .header(_, title):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: title, sectionId: self.section)
        case let .choice(_, _, choice, title, checked):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: checked, zeroSeparatorInsets: false, sectionId: self.section, action: { select(choice) })
        case let .info(_, text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        case let .reset(title):
            return ItemListActionItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { select(.reset) })
        }
    }
}

private func astroAppearanceEntries(selection: AstroAppearanceSelection, increaseContrast: Bool, russian: Bool) -> [AstroAppearanceEntry] {
    let options = selection.options
    var entries: [AstroAppearanceEntry] = [.header(-1, russian ? "ПРОФИЛИ ОФОРМЛЕНИЯ" : "APPEARANCE PROFILES")]
    for (index, profile) in AstroAppearanceProfile.allCases.enumerated() {
        let title: String
        switch profile {
        case .standard: title = russian ? "Обычный" : "Standard"
        case .work: title = russian ? "Работа" : "Work"
        case .home: title = russian ? "Дом" : "Home"
        case .night: title = russian ? "Ночь" : "Night"
        }
        entries.append(.choice(-1, index, .profile(profile), title, selection.profile == profile))
    }
    entries.append(.info(-1, russian
        ? "Профили переключаются вручную. Настройки ниже сохраняются для выбранного профиля. Светлый и тёмный режимы по-прежнему переключает Telegram."
        : "Switch profiles manually. The choices below are saved for the selected profile. Telegram still controls when light or dark mode applies."))
    entries.append(.header(0, "LOCAL PRESETS"))
    for (index, option) in AstroAppearancePalettePreset.allCases.enumerated() {
        let title: String
        switch option {
        case .native: title = "Telegram Base · No Preset"
        case .harbor: title = "Harbor · Cool Blue"
        case .meadow: title = "Meadow · Soft Green"
        case .graphite: title = "Graphite · Gray"
        case .ember: title = "Ember · Warm Copper"
        }
        entries.append(.choice(0, index, .preset(option), title, options.preset == option))
    }
    if increaseContrast {
        entries.append(.info(0, "iOS Increase Contrast is on. AstroGram is using your native appearance while it's enabled. Your choices below are saved."))
    } else {
        entries.append(.info(0, "Presets combine a light and dark palette, a solid chat wallpaper, and bubble shapes. Your day/night schedule and saved Telegram appearance stay intact. Installed themes with an unknown light/dark mode and individual chat themes can take priority."))
    }

    entries.append(.header(1, "ACCENT COLOR"))
    for (index, option) in AstroAppearanceAccent.allCases.enumerated() {
        let title: String
        switch option {
        case .preset: title = "From the Preset or Telegram"
        case .blue: title = "Blue"
        case .teal: title = "Teal"
        case .violet: title = "Violet"
        case .amber: title = "Amber"
        }
        entries.append(.choice(1, index, .accent(option), title, options.accent == option))
    }
    entries.append(.info(1, "Accent overrides apply to AstroGram presets and built-in Telegram themes, not installed custom themes."))

    entries.append(.header(2, "CHAT BUBBLES"))
    entries.append(.choice(2, 0, .bubbles(.preset), "From the Preset or Telegram", options.bubbleShape == .preset))
    entries.append(.choice(2, 1, .bubbles(.rounded), "Rounded", options.bubbleShape == .rounded))
    entries.append(.choice(2, 2, .bubbles(.compact), "Compact Corners", options.bubbleShape == .compact))
    entries.append(.choice(2, 3, .bubbles(.balanced), russian ? "Умеренное скругление" : "Soft Square", options.bubbleShape == .balanced))

    entries.append(.header(3, "SENDER LABEL COLORS"))
    entries.append(.choice(3, 0, .senders(.theme), "Theme Colors", options.senderColors == .theme))
    entries.append(.choice(3, 1, .senders(.soft), "Softer Colors", options.senderColors == .soft))
    entries.append(.choice(3, 2, .senders(.neutral), "Neutral Text", options.senderColors == .neutral))
    entries.append(.info(3, "Applies to sender names inside message bubbles. Does not change profile colors others see. Reopen a chat if an existing message has not refreshed."))
    if options != AstroAppearanceOptions() {
        let title = russian ? "Убрать оформление AstroGram в этом профиле" : "Remove AstroGram Styling from This Profile"
        entries.append(.reset(title))
    }
    return entries
}

func astroAppearancePreferencesController(context: AccountContext) -> ViewController {
    let preferences = AstroAppearancePreferences()
    let selections = Signal<(AstroAppearanceSelection, Bool), NoError> { subscriber in
        let publish = {
            subscriber.putNext((preferences.selection, UIAccessibility.isDarkerSystemColorsEnabled))
        }
        let names: [Notification.Name] = [AstroAppearancePreferences.didChange, UIAccessibility.darkerSystemColorsStatusDidChangeNotification]
        let observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in publish() }
        }
        Queue.mainQueue().async(publish)
        return ActionDisposable {
            for observer in observers {
                NotificationCenter.default.removeObserver(observer)
            }
        }
    }
    let select: (AstroAppearanceChoice) -> Void = { choice in
        var options = preferences.options
        switch choice {
        case let .profile(profile):
            preferences.selectProfile(profile)
            return
        case let .preset(value): options.preset = value
        case let .accent(value): options.accent = value
        case let .bubbles(value): options.bubbleShape = value
        case let .senders(value): options.senderColors = value
        case .reset: options = AstroAppearanceOptions()
        }
        preferences.setOptions(options)
    }
    let state = combineLatest(context.sharedContext.presentationData, selections)
    |> map { presentation, selection -> (ItemListControllerState, (ItemListNodeState, (AstroAppearanceChoice) -> Void)) in
        let data = ItemListPresentationData(presentation)
        return (ItemListControllerState(presentationData: data, title: .text("AstroGram Appearance"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: astroAppearanceEntries(selection: selection.0, increaseContrast: selection.1, russian: presentation.strings.baseLanguageCode.hasPrefix("ru")), style: .blocks), select))
    }
    return ItemListController(context: context, state: state)
}
