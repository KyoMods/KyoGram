import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroChatListPreferenceEntry: ItemListNodeEntry {
    let order: Int
    let option: AstroChatListOption
    let value: Bool
    let enabled: Bool

    var section: ItemListSectionId { return 0 }
    var stableId: Int { return self.order }
    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.order < rhs.order }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let set = arguments as! (AstroChatListOption, Bool) -> Void
        let title: String
        switch self.option {
        case .hideAllChatsTab: title = language.text("ChatList.HideAllChatsTabWhenFolders", "Hide All Chats Tab When Folders Exist", "Скрывать вкладку «Все чаты», если есть папки")
        case .compactFolderTitles: title = language.text("ChatList.ShorterFolderNames", "Shorter Folder Names", "Сокращать названия папок")
        case .rememberFolder: title = language.text("ChatList.RememberTheLastFolder", "Remember the Last Folder", "Запоминать последнюю открытую папку")
        case .compactRows: title = language.text("ChatList.CompactChats", "Compact Chats", "Компактный список чатов")
        case .compactPreview: title = language.text("ChatList.OneLineMessagePreviews", "One-Line Message Previews", "Текст сообщения в одну строку")
        case .disableSwipes: title = language.text("ChatList.DisableChatSwipeActions", "Disable Chat Swipe Actions", "Отключить действия с чатом по свайпу")
        case .hideDeleteSwipe: title = language.text("ChatList.RemoveDeleteFromSwipeActions", "Remove Delete from Swipe Actions", "Убрать удаление из действий по свайпу")
        case .hideStoryStrip: title = language.text("ChatList.HideStoriesAboveChats", "Hide Stories Above Chats", "Скрыть истории над списком чатов")
        case .confirmOpeningStory: title = language.text("ChatList.ConfirmOpeningStoriesFromChats", "Confirm Opening Stories from Chats", "Спрашивать перед открытием истории из чата")
        case .searchClockAndWeek: title = language.text("ChatList.ClockAndWeekUnderSearch", "Clock and Week Under Search", "Часы и неделя под строкой поиска")
        case .readingRows: title = language.text("ChatList.ReadingLayoutForChats", "Reading Layout for Chats", "Больше места для названий чатов")
        }
        let text: String?
        switch self.option {
        case .readingRows:
            text = language.text("ChatList.MovesTheTimeAndDeliveryStatus", "Chat names and message previews use up to three lines each, depending on length. One-line previews still take priority.", "Названия чатов и текст сообщений занимают до трёх строк каждое, в зависимости от длины текста. Настройка превью в одну строку имеет приоритет.")
        case .compactPreview:
            text = language.text("ChatList.OneLineOverridesExpandedRows", "Shows the message text on one line in the chat list, even in the expanded layout.", "В списке чатов текст сообщения занимает одну строку даже в расширенном виде.")
        case .disableSwipes:
            text = language.text("ChatList.RowSwipesDoNotAffectNavigation", "Turns off actions on chat rows. Switching folders and swiping back still work.", "Отключает действия при свайпе по строке чата. Переключение папок и свайп назад остаются.")
        default:
            text = nil
        }
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, text: text, value: self.value, enabled: self.enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { set(self.option, $0) })
    }
}

func astroChatListPreferencesController(context: AccountContext) -> ViewController {
    let preferences = AstroChatListPreferences()
    let options = AstroChatListOption.allCases
    let snapshot = ValuePromise(options.map { preferences[$0] }, ignoreRepeated: true)
    let set: (AstroChatListOption, Bool) -> Void = { option, value in
        preferences[option] = value
        if option == .rememberFolder && !value {
            preferences.clearRememberedSelection(accountId: context.account.peerId.toInt64())
        }
        snapshot.set(options.map { preferences[$0] })
    }
    let state = combineLatest(context.sharedContext.presentationData, snapshot.get())
    |> map { presentation, values -> (ItemListControllerState, (ItemListNodeState, (AstroChatListOption, Bool) -> Void)) in
        let data = ItemListPresentationData(presentation)
        let swipesDisabled = options.firstIndex(of: .disableSwipes).map { values[$0] } ?? false
        let entries = zip(options, values).enumerated().map { index, item in
            return AstroChatListPreferenceEntry(order: index, option: item.0, value: item.1, enabled: item.0 != .hideDeleteSwipe || !swipesDisabled)
        }
        let language = AstroSettingsLanguage(strings: presentation.strings)
        let controller = ItemListControllerState(presentationData: data, title: .text(language.text("ChatList.ChatListAndStories", "Chat List and Stories", "Список чатов и истории")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back))
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), set))
    }
    return ItemListController(context: context, state: state)
}
