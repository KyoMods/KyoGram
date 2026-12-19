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
        let args = arguments as! AstroProfilePreferencesArguments
        switch self {
        case let .option(_, option, value):
            let title: String
            switch option {
            case .identifiers: title = "Show ID and Profile Photo Data Center"
            case .creationDate: title = "Show Group or Channel Creation Date"
            case .registrationDate: title = "Show Registration Month When Telegram Provides It"
            case .mutualContact: title = "Show Mutual Contact Status"
            }
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { args.setOption(option, $0) })
        case .decorationHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "LOCAL APPEARANCE", sectionId: self.section)
        case let .decoration(option, value):
            let title: String
            let description: String
            switch option {
            case .statusGlass:
                title = "Glass Behind Profile Emoji Status"
                description = "Styles existing emoji statuses, without adding an emoji, a Premium badge, or a verification mark."
            case .giftGlass:
                title = "Glass Behind Profile Gifts"
                description = "Styles the existing gifts preview and visible gift statuses. Does not add or change gifts."
            case .avatarRing:
                title = "Accent Ring on Your Profile Photo"
                description = "Draws a thin ring inside your photo using the theme accent. The ring is hidden while there is a story indicator."
            case .floatingBubbles:
                title = "Floating Bubbles on My Profile"
                description = "Adds a few subtle bubbles behind your photo on the My Profile screen. Only you can see them. They pause when the profile isn't visible or when accessibility or power settings ask for fewer effects."
            case .cardLayout:
                let russian = presentationData.strings.baseLanguageCode.hasPrefix("ru")
                title = russian ? "Альтернативная карточка профиля" : "Alternative Profile Card"
                description = russian
                    ? "Новая компоновка аватара и имени в обычных профилях на iPhone. Видна только вам."
                    : "An alternate avatar and name layout in ordinary iPhone profiles. Only you see it."
            }
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, text: description, value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { args.setDecoration(option, $0) })
        case let .alias(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: NSAttributedString(string: ""), text: value, placeholder: "Your local-only profile name", maxLength: 48, sectionId: self.section, textUpdated: args.setAlias, action: {})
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
        let controller = ItemListControllerState(presentationData: data, title: .text("Profile Information"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back))
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), args))
    }
    return ItemListController(context: context, state: state)
}
