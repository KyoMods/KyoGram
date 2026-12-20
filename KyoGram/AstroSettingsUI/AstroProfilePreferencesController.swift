import Foundation
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroProfilePreferencesArguments {
    let setOption: (AstroProfileOption, Bool) -> Void
    let setAlias: (String) -> Void
    let setDecoration: (AstroProfileDecoration, Bool) -> Void
}

private enum AstroProfilePreferenceEntry: ItemListNodeEntry {
    case option(Int, AstroProfileOption, Bool)
    case alias(String)
    case decorationHeader
    case decoration(AstroProfileDecoration, Bool)

    var section: ItemListSectionId {
        switch self {
        case .option, .alias: return 0
        case .decorationHeader, .decoration: return 1
        }
    }
    var stableId: Int {
        switch self {
        case let .option(index, _, _): return index
        case .alias: return 10
        case .decorationHeader: return 11
        case .decoration(.statusGlass, _): return 12
        case .decoration(.giftGlass, _): return 13
        case .decoration(.avatarRing, _): return 14
        case .decoration(.floatingBubbles, _): return 15
        case .decoration(.cardLayout, _): return 16
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let args = arguments as! AstroProfilePreferencesArguments
        switch self {
        case let .option(_, option, value):
            let title: String
            switch option {
            case .peerId: title = language.text("Profile.ShowPeerId", "Show Telegram ID", "Показывать ID Telegram")
            case .photoDataCenter: title = language.text("Profile.ShowPhotoDataCenter", "Show profile photo data center", "Показывать дата-центр фото профиля")
            case .creationDate: title = language.text("Profile.ShowGroupOrChannelCreationDate", "Show Group or Channel Creation Date", "Показывать дату создания группы или канала")
            case .registrationDate: title = language.text("Profile.ShowRegistrationMonthWhenTelegramProvides", "Show Registration Month When Telegram Provides It", "Показывать месяц регистрации, если он известен Telegram")
            case .mutualContact: title = language.text("Profile.ShowMutualContactStatus", "Show Mutual Contact Status", "Показывать, добавили ли вы друг друга в контакты")
            }
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { args.setOption(option, $0) })
        case .decorationHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Profile.LocalAppearance", "LOCAL APPEARANCE", "Оформление на этом устройстве"), sectionId: self.section)
        case let .decoration(option, value):
            let title: String
            let description: String
            switch option {
            case .statusGlass:
                title = language.text("Profile.GlassBehindProfileEmojiStatus", "Glass Behind Profile Emoji Status", "Стеклянный фон эмодзи-статуса")
                description = language.text("Profile.StylesExistingEmojiStatusesWithoutAdding", "Styles existing emoji statuses, without adding an emoji, a Premium badge, or a verification mark.", "Меняет фон имеющихся эмодзи-статусов. Не добавляет эмодзи, значок Premium или отметку о верификации.")
            case .giftGlass:
                title = language.text("Profile.GlassBehindProfileGifts", "Glass Behind Profile Gifts", "Стеклянный фон подарков")
                description = language.text("Profile.StylesTheExistingGiftsPreviewAnd", "Styles the existing gifts preview and visible gift statuses. Does not add or change gifts.", "Меняет оформление предпросмотра подарков и видимых статусов. Сами подарки не меняются.")
            case .avatarRing:
                title = language.text("Profile.AccentRingOnYourProfilePhoto", "Accent Ring on Your Profile Photo", "Обводка фото профиля")
                description = language.text("Profile.DrawsAThinRingInsideYour", "Draws a ring inside your profile photo without covering the story indicator. Hidden when the photo is expanded.", "Обводит ваше фото изнутри, не перекрывая кольцо истории. При разворачивании фото обводка скрывается.")
            case .floatingBubbles:
                title = language.text("Profile.FloatingBubblesOnMyProfile", "Floating Bubbles on My Profile", "Пузырьки в моём профиле")
                description = language.text("Profile.AddsAFewSubtleBubblesBehind", "Adds a few subtle bubbles behind your photo on the My Profile screen. Only you can see them. They pause when the profile isn't visible or when accessibility or power settings ask for fewer effects. No gifts are needed.", "За вашим фото в разделе «Мой профиль» появляются пузырьки. Их видите только вы. Анимация останавливается, когда профиль закрыт, а также при ограничении эффектов в настройках устройства. Подарки для этого не нужны.")
            case .cardLayout:
                title = language.text("Profile.AlternativeProfileCard", "Alternative Profile Card", "Альтернативная карточка профиля")
                description = language.text("Profile.AnAlternateAvatarAndNameLayout", "An alternate avatar and name layout in ordinary iPhone profiles. Only you see it.", "Новая компоновка аватара и имени в обычных профилях на iPhone. Видна только вам.")
            }
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, text: description, value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { args.setDecoration(option, $0) })
        case let .alias(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: NSAttributedString(string: ""), text: value, placeholder: language.text("Profile.YourLocalOnlyProfileName", "Your local-only profile name", "Ваше имя на этом устройстве"), maxLength: 48, sectionId: self.section, textUpdated: args.setAlias, action: {})
        }
    }
}

func astroProfilePreferencesController(context: AccountContext) -> ViewController {
    let preferences = AstroProfilePreferences()
    let accountId = context.account.peerId.toInt64()
    let options = AstroProfileOption.allCases
    let optionValues = ValuePromise(options.map { preferences[$0] }, ignoreRepeated: true)
    let alias = ValuePromise(preferences.alias(accountId: accountId) ?? "", ignoreRepeated: true)
    let accountRecordId = context.account.id.int64
    let decorations = AstroProfileDecoration.allCases
    let readDecorations = { decorations.map { preferences.decoration($0, accountRecordId: accountRecordId) } }
    let decorationValues = ValuePromise(readDecorations(), ignoreRepeated: true)
    let args = AstroProfilePreferencesArguments(setOption: { option, value in
        preferences[option] = value
        optionValues.set(options.map { preferences[$0] })
    }, setAlias: { value in
        preferences.setAlias(value, accountId: accountId)
        alias.set(value)
    }, setDecoration: { option, value in
        preferences.setDecoration(option, enabled: value, accountRecordId: accountRecordId)
        decorationValues.set(readDecorations())
    })

    let state = combineLatest(context.sharedContext.presentationData, optionValues.get(), alias.get(), decorationValues.get())
    |> map { presentation, values, aliasValue, decorationValues -> (ItemListControllerState, (ItemListNodeState, AstroProfilePreferencesArguments)) in
        let data = ItemListPresentationData(presentation)
        var entries = zip(options, values).enumerated().map { index, item in
            return AstroProfilePreferenceEntry.option(index, item.0, item.1)
        }
        entries.append(.alias(aliasValue))
        entries.append(.decorationHeader)
        entries.append(contentsOf: zip(decorations, decorationValues).map { .decoration($0.0, $0.1) })
        let language = AstroSettingsLanguage(strings: presentation.strings)
        let controller = ItemListControllerState(presentationData: data, title: .text(language.text("Profile.ProfileInformation", "Profile Information", "Информация профиля")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back))
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), args))
    }
    return ItemListController(context: context, state: state)
}
