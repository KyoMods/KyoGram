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
        let tr = AstroSettingsLanguage(languageCode: presentationData.strings.astroSettingsLanguageCode).text
        let set = arguments as! (AstroChatListOption, Bool) -> Void
        let title: String
        switch self.option {
        case .hideAllChatsTab: title = tr("Hide All Chats Tab When Folders Exist", "Скрывать вкладку «Все чаты», если есть папки")
        case .compactFolderTitles: title = tr("Shorter Folder Names", "Сокращать названия папок")
        case .rememberFolder: title = tr("Remember the Last Folder", "Запоминать последнюю открытую папку")
        case .compactRows: title = tr("Compact Chats", "Компактный список чатов")
        case .compactPreview: title = tr("One-Line Message Previews", "Текст сообщения в одну строку")
        case .disableSwipes: title = tr("Disable Chat Swipe Actions", "Отключить действия с чатом по свайпу")
        case .hideDeleteSwipe: title = tr("Remove Delete from Swipe Actions", "Убрать удаление из действий по свайпу")
        case .hideStoryStrip: title = tr("Hide Stories Above Chats", "Скрыть истории над списком чатов")
        case .confirmOpeningStory: title = tr("Confirm Opening Stories from Chats", "Спрашивать перед открытием истории из чата")
        case .searchClockAndWeek: title = tr("Clock and Week Under Search", "Часы и неделя под строкой поиска")
        case .readingRows: title = tr("Reading Layout for Chats", "Больше места для названий чатов")
        }
        let text = self.option == .readingRows ? tr("Moves the time and delivery status below the preview to leave more room for names. Search, chat pickers, and special rows keep the standard layout.", "Время и статус доставки отображаются под текстом сообщения. В поиске, при выборе чата и в служебных строках сохраняется обычный вид.") : nil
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
        let tr = AstroSettingsLanguage(languageCode: presentation.strings.astroSettingsLanguageCode).text
        let controller = ItemListControllerState(presentationData: data, title: .text(tr("Chat List and Stories", "Список чатов и истории")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back))
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), set))
    }
    return ItemListController(context: context, state: state)
}
