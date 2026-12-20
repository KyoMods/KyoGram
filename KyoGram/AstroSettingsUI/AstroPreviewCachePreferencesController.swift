import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroPreviewCleanupArguments {
    let select: (AstroPreviewCleanupInterval) -> Void
    let setCategory: (AstroPreviewCleanupCategory, Bool) -> Void
}

private enum AstroPreviewCleanupEntry: ItemListNodeEntry {
    case interval(AstroPreviewCleanupInterval, Bool)
    case category(AstroPreviewCleanupCategory, Bool)
    case information

    var section: ItemListSectionId { return 0 }
    var stableId: Int {
        switch self {
        case let .interval(interval, _): return interval.rawValue
        case .category(.videoFirstFrames, _): return 60
        case .category(.stickerFirstFrames, _): return 61
        case .information: return 62
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let tr = AstroSettingsLanguage(languageCode: presentationData.strings.astroSettingsLanguageCode).text
        let args = arguments as! AstroPreviewCleanupArguments
        switch self {
        case let .interval(interval, selected):
            let title: String
            switch interval {
            case .off: title = tr("Off", "Выключено")
            case .weekly: title = tr("Weekly When Opening KyoGram", "Раз в неделю при открытии KyoGram")
            case .monthly: title = tr("Every 30 Days When Opening KyoGram", "Каждые 30 дней при открытии KyoGram")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { args.select(interval) })
        case let .category(category, selected):
            let title = category == .videoFirstFrames ? tr("Video Preview Frames", "Миниатюры видео") : tr("Sticker Preview Frames", "Миниатюры стикеров")
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, value: selected, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { args.setCategory(category, $0) })
        case .information:
            return ItemListTextItem(presentationData: presentationData, text: .plain(tr("Removes old preview frames only when their original media is still cached. It never removes messages, downloads or drafts.", "Удаляются только старые миниатюры, если исходные файлы ещё в кеше. Сообщения, загрузки и черновики сохраняются.")), sectionId: self.section)
        }
    }
}

func astroPreviewCachePreferencesController(context: AccountContext) -> ViewController {
    let id = context.account.id.int64
    let preferences = AstroPreviewCachePreferences()
    let interval = ValuePromise(preferences.interval(accountId: id), ignoreRepeated: true)
    let categories = ValuePromise(preferences.categories(accountId: id), ignoreRepeated: true)
    let args = AstroPreviewCleanupArguments(select: { value in
        if preferences.interval(accountId: id) != value {
            preferences.setInterval(value, accountId: id)
            interval.set(value)
        }
    }, setCategory: { category, enabled in
        var selected = preferences.categories(accountId: id)
        if enabled { selected.insert(category) } else { selected.remove(category) }
        preferences.setCategories(selected, accountId: id)
        categories.set(selected)
    })

    let state = combineLatest(context.sharedContext.presentationData, interval.get(), categories.get())
    |> map { presentation, interval, categories -> (ItemListControllerState, (ItemListNodeState, AstroPreviewCleanupArguments)) in
        let data = ItemListPresentationData(presentation)
        let tr = AstroSettingsLanguage(languageCode: presentation.strings.astroSettingsLanguageCode).text
        var entries = AstroPreviewCleanupInterval.allCases.map { AstroPreviewCleanupEntry.interval($0, $0 == interval) }
        entries.append(contentsOf: AstroPreviewCleanupCategory.allCases.map { .category($0, categories.contains($0)) })
        entries.append(.information)
        return (ItemListControllerState(presentationData: data, title: .text(tr("Preview Cache Cleanup", "Очистка кеша миниатюр")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), args))
    }
    return ItemListController(context: context, state: state)
}
