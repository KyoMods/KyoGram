import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroPowerOptionEntry: ItemListNodeEntry {
    let order: Int
    let option: AstroPowerOption
    let value: Bool

    var section: ItemListSectionId { return 0 }
    var stableId: Int { return self.order }
    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.order < rhs.order }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let set = arguments as! (AstroPowerOption, Bool) -> Void
        let title: String
        switch self.option {
        case .cap60: title = "Limit UI Animations to 60 FPS"
        case .thermalAdaptation: title = "Lower UI Animation Rate When Hot"
        case .pauseBackgroundPreviewLoading: title = "Pause Story Preloading in the Background"
        case .protectAtCriticalHeat: title = "Limit Animations and Preloads at Critical Heat"
        }
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, value: self.value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { set(self.option, $0) })
    }
}

func astroPowerPreferencesController(context: AccountContext) -> ViewController {
    let preferences = AstroPowerPreferences()
    let options = AstroPowerOption.allCases
    let snapshot = ValuePromise(options.map { preferences[$0] }, ignoreRepeated: true)
    let set: (AstroPowerOption, Bool) -> Void = { option, value in
        preferences[option] = value
        snapshot.set(options.map { preferences[$0] })
    }
    let state = combineLatest(context.sharedContext.presentationData, snapshot.get())
    |> map { presentation, values -> (ItemListControllerState, (ItemListNodeState, (AstroPowerOption, Bool) -> Void)) in
        let data = ItemListPresentationData(presentation)
        let entries = zip(options, values).enumerated().map { index, item in
            return AstroPowerOptionEntry(order: index, option: item.0, value: item.1)
        }
        let controller = ItemListControllerState(presentationData: data, title: .text("Power and Animation"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back))
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), set))
    }
    return ItemListController(context: context, state: state)
}
