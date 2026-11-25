import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

public let astroSettingsTitle = "AstroGram Settings"

private struct FAQShortcutEntry: ItemListNodeEntry {
    let enabled: Bool

    var section: ItemListSectionId { 0 }
    var stableId: Int { 0 }

    static func <(lhs: Self, rhs: Self) -> Bool {
        false
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        ItemListSwitchItem(
            presentationData: presentationData,
            systemStyle: .glass,
            title: "Show FAQ Shortcut",
            value: self.enabled,
            sectionId: self.section,
            style: .blocks,
            updated: arguments as! (Bool) -> Void
        )
    }
}

public func astroSettingsController(
    context: AccountContext,
    onFAQShortcutChanged: @escaping () -> Void
) -> ViewController {
    let settings = AstroSettings()
    let enabled = ValuePromise(settings.showFAQShortcut, ignoreRepeated: true)
    let update: (Bool) -> Void = { value in
        guard settings.showFAQShortcut != value else {
            return
        }
        settings.showFAQShortcut = value
        enabled.set(value)
        onFAQShortcutChanged()
    }

    let state = combineLatest(context.sharedContext.presentationData, enabled.get())
    |> map { presentationData, enabled -> (ItemListControllerState, (ItemListNodeState, (Bool) -> Void)) in
        let listPresentationData = ItemListPresentationData(presentationData)
        let controllerState = ItemListControllerState(
            presentationData: listPresentationData,
            title: .text(astroSettingsTitle),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        let listState = ItemListNodeState(
            presentationData: listPresentationData,
            entries: [FAQShortcutEntry(enabled: enabled)],
            style: .blocks
        )
        return (controllerState, (listState, update))
    }
    return ItemListController(context: context, state: state)
}
