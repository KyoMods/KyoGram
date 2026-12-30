import AccountContext
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct KyoPreviewCleanupArguments {
    let select: (KyoPreviewCleanupInterval) -> Void
    let setCategory: (KyoPreviewCleanupCategory, Bool) -> Void
}

private enum KyoPreviewCleanupEntry: ItemListNodeEntry {
    case interval(KyoPreviewCleanupInterval, Bool)
    case category(KyoPreviewCleanupCategory, Bool)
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
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let args = arguments as! KyoPreviewCleanupArguments
        switch self {
        case let .interval(interval, selected):
            let title: String
            switch interval {
            case .off: title = language.text("PreviewCache.Off", "Off", "Выключено")
            case .weekly: title = language.text("PreviewCache.WeeklyWhenOpeningKyogram", "Weekly When Opening KyoGram", "Раз в неделю при открытии KyoGram")
            case .monthly: title = language.text("PreviewCache.Every30DaysWhenOpeningKyogram", "Every 30 Days When Opening KyoGram", "Каждые 30 дней при открытии KyoGram")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { args.select(interval) })
        case let .category(category, selected):
            let title = category == .videoFirstFrames ? language.text("PreviewCache.VideoPreviewFrames", "Video Preview Frames", "Миниатюры видео") : language.text("PreviewCache.StickerPreviewFrames", "Sticker Preview Frames", "Миниатюры стикеров")
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, value: selected, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { args.setCategory(category, $0) })
        case .information:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("PreviewCache.RemovesOldPreviewFramesOnlyWhen", "Removes old preview frames only when their original media is still cached. It never removes messages, downloads or drafts.", "Удаляются только старые миниатюры, если исходные файлы ещё в кеше. Сообщения, загрузки и черновики сохраняются.")), sectionId: self.section)
        }
    }
}

func kyoPreviewCachePreferencesController(context: AccountContext) -> ViewController {
    let id = context.account.id.int64
    let preferences = KyoPreviewCachePreferences()
    let interval = ValuePromise(preferences.interval(accountId: id), ignoreRepeated: true)
    let categories = ValuePromise(preferences.categories(accountId: id), ignoreRepeated: true)
    let args = KyoPreviewCleanupArguments(select: { value in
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
    |> map { presentation, interval, categories -> (ItemListControllerState, (ItemListNodeState, KyoPreviewCleanupArguments)) in
        let data = ItemListPresentationData(presentation)
        let language = KyoSettingsLanguage(strings: presentation.strings)
        var entries = KyoPreviewCleanupInterval.allCases.map { KyoPreviewCleanupEntry.interval($0, $0 == interval) }
        entries.append(contentsOf: KyoPreviewCleanupCategory.allCases.map { .category($0, categories.contains($0)) })
        entries.append(.information)
        return (ItemListControllerState(presentationData: data, title: .text(language.text("PreviewCache.PreviewCacheCleanup", "Preview Cache Cleanup", "Очистка кеша миниатюр")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), args))
    }
    return ItemListController(context: context, state: state)
}
