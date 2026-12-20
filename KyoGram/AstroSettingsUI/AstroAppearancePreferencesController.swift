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

private func astroAppearanceEntries(selection: AstroAppearanceSelection, increaseContrast: Bool, language: AstroSettingsLanguage) -> [AstroAppearanceEntry] {
    let tr = language.text
    let russian = language.isRussian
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
    entries.append(.header(0, tr("LOCAL PRESETS", "Наборы оформления")))
    for (index, option) in AstroAppearancePalettePreset.allCases.enumerated() {
        let title: String
        switch option {
        case .iMessage: title = "iMessage"
        case .chatGPT: title = "ChatGPT"
        case .native: title = tr("Telegram Base · No Preset", "Оформление Telegram · Без набора")
        case .harbor: title = tr("Harbor · Cool Blue", "Гавань · Холодный синий")
        case .meadow: title = tr("Meadow · Soft Green", "Луг · Мягкий зелёный")
        case .graphite: title = tr("Graphite · Gray", "Графит · Серый")
        case .ember: title = tr("Ember · Warm Copper", "Угли · Тёплая медь")
        }
        entries.append(.choice(0, index, .preset(option), title, options.preset == option))
    }
    if increaseContrast {
        entries.append(.info(0, tr("iOS Increase Contrast is on. KyoGram is using your native appearance while it's enabled. Your choices below are saved.", "В iOS включено увеличение контраста. Пока оно действует, KyoGram использует обычное оформление. Выбранные ниже настройки сохраняются.")))
    } else {
        entries.append(.info(0, tr("iMessage and ChatGPT preview the layout of messages and the composer in both day and night modes. Your Telegram schedule, personal wallpaper and individual chat themes stay intact. Choose Telegram Base to turn the preset off.", "В наборах iMessage и ChatGPT до применения можно посмотреть сообщения и строку ввода в светлом и тёмном режиме. Расписание Telegram, ваши обои и темы отдельных чатов сохраняются. Чтобы отключить набор, выберите «Оформление Telegram».")))
    }

    entries.append(.header(1, tr("ACCENT COLOR", "Акцентный цвет")))
    for (index, option) in AstroAppearanceAccent.allCases.enumerated() {
        let title: String
        switch option {
        case .preset: title = tr("From the Preset or Telegram", "Из набора или темы Telegram")
        case .blue: title = tr("Blue", "Синий")
        case .teal: title = tr("Teal", "Бирюзовый")
        case .violet: title = tr("Violet", "Фиолетовый")
        case .amber: title = tr("Amber", "Янтарный")
        }
        entries.append(.choice(1, index, .accent(option), title, options.accent == option))
    }
    entries.append(.info(1, tr("Accent overrides apply to KyoGram presets and built-in Telegram themes, not installed custom themes.", "Выбранный цвет применяется к наборам KyoGram и встроенным темам Telegram, но не к установленным пользовательским темам.")))

    entries.append(.header(2, tr("CHAT BUBBLES", "Форма сообщений")))
    entries.append(.choice(2, 0, .bubbles(.preset), tr("From the Preset or Telegram", "Из набора или темы Telegram"), options.bubbleShape == .preset))
    entries.append(.choice(2, 1, .bubbles(.rounded), tr("Rounded", "Скруглённые углы"), options.bubbleShape == .rounded))
    entries.append(.choice(2, 2, .bubbles(.compact), tr("Compact Corners", "Небольшое скругление"), options.bubbleShape == .compact))
    entries.append(.choice(2, 3, .bubbles(.balanced), russian ? "Умеренное скругление" : "Soft Square", options.bubbleShape == .balanced))

    entries.append(.header(3, tr("SENDER LABEL COLORS", "Цвет имён отправителей")))
    entries.append(.choice(3, 0, .senders(.theme), tr("Theme Colors", "Цвета темы"), options.senderColors == .theme))
    entries.append(.choice(3, 1, .senders(.soft), tr("Softer Colors", "Приглушённые цвета"), options.senderColors == .soft))
    entries.append(.choice(3, 2, .senders(.neutral), tr("Neutral Text", "Нейтральный цвет"), options.senderColors == .neutral))
    entries.append(.info(3, tr("Applies to sender names inside message bubbles. Does not change profile colors others see. Reopen a chat if an existing message has not refreshed.", "Меняет цвет имён в сообщениях, но не оформление профилей у других людей. Если цвет не обновился, откройте чат заново.")))
    if options != AstroAppearanceOptions() {
        let title = russian ? "Убрать оформление KyoGram в этом профиле" : "Remove KyoGram Styling from This Profile"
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
    var preview: ((AstroAppearancePalettePreset) -> Void)?
    let select: (AstroAppearanceChoice) -> Void = { choice in
        var options = preferences.options
        switch choice {
        case let .profile(profile):
            preferences.selectProfile(profile)
            return
        case let .preset(value):
            if value.detailedTheme(dark: false) != nil {
                preview?(value)
                return
            }
            options.preset = value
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
        let language = AstroSettingsLanguage(languageCode: presentation.strings.astroSettingsLanguageCode)
        return (ItemListControllerState(presentationData: data, title: .text(language.text("KyoGram Appearance", "Темы оформления KyoGram")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: astroAppearanceEntries(selection: selection.0, increaseContrast: selection.1, language: language), style: .blocks), select))
    }
    let controller = ItemListController(context: context, state: state)
    preview = { [weak controller] preset in
        guard let controller else { return }
        let profile = preferences.selection.profile
        controller.push(astroDetailedThemePreviewController(context: context, preset: preset, apply: {
            let current = preferences.selection
            guard current.profile == profile else { return }
            var options = current.options
            options.preset = preset
            preferences.setOptions(options)
        }))
    }
    return controller
}
