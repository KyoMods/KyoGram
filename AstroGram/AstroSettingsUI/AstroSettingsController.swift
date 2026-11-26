import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

public let astroSettingsTitle = "AstroGram Settings"

private enum AstroSettingsEntry: ItemListNodeEntry {
    case faq(Bool)
    case background(Bool)
    case backgroundDescription

    var section: ItemListSectionId {
        switch self { case .faq: return 0; case .background, .backgroundDescription: return 1 }
    }
    var stableId: Int {
        switch self { case .faq: return 0; case .background: return 1; case .backgroundDescription: return 2 }
    }
    static func <(lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }
    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let update = arguments as! (Bool, Bool) -> Void
        switch self {
        case let .faq(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Show FAQ Shortcut", value: enabled, sectionId: self.section, style: .blocks, updated: { update(true, $0) })
        case let .background(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Background Notifications", value: enabled, sectionId: self.section, style: .blocks, updated: { update(false, $0) })
        case .backgroundDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Receive notifications in the background when standard push notifications are unavailable. Delivery depends on iOS limitations."), sectionId: self.section)
        }
    }
}

public func astroSettingsController(
    context: AccountContext,
    onFAQShortcutChanged: @escaping () -> Void
) -> ViewController {
    let settings = AstroSettings()
    let enabled = ValuePromise(settings.showFAQShortcut, ignoreRepeated: true)
    let background = ValuePromise(settings.backgroundNotifications, ignoreRepeated: true)
    let update: (Bool, Bool) -> Void = { isFAQ, value in
        if isFAQ {
            settings.showFAQShortcut = value
            enabled.set(value)
            onFAQShortcutChanged()
        } else {
            settings.backgroundNotifications = value
            background.set(value)
        }
    }

    let state = combineLatest(context.sharedContext.presentationData, enabled.get(), background.get())
    |> map { presentationData, enabled, background -> (ItemListControllerState, (ItemListNodeState, (Bool, Bool) -> Void)) in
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
            entries: [AstroSettingsEntry.faq(enabled), .background(background), .backgroundDescription],
            style: .blocks
        )
        return (controllerState, (listState, update))
    }
    return ItemListController(context: context, state: state)
}
