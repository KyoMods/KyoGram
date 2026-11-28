import Foundation
import AccountContext
import ActivityKit
import AstroLiveActivity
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
    case extended(Bool)
    case extendedDescription

    var section: ItemListSectionId {
        switch self { case .faq: return 0; case .background, .backgroundDescription, .extended, .extendedDescription: return 1 }
    }
    var stableId: Int {
        switch self { case .faq: return 0; case .background: return 1; case .backgroundDescription: return 2; case .extended: return 3; case .extendedDescription: return 4 }
    }
    static func <(lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }
    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let update = arguments as! (Int, Bool) -> Void
        switch self {
        case let .faq(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Show FAQ Shortcut", value: enabled, sectionId: self.section, style: .blocks, updated: { update(0, $0) })
        case let .background(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Background Notifications", value: enabled, sectionId: self.section, style: .blocks, updated: { update(1, $0) })
        case .backgroundDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Receive notifications in the background when standard push notifications are unavailable. Delivery depends on iOS limitations."), sectionId: self.section)
        case let .extended(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Extended Background Activity", value: enabled, sectionId: self.section, style: .blocks, updated: { update(2, $0) })
        case .extendedDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Plays silent audio in the background and shows a Live Activity. May increase battery use and interfere with audio. Requires Background Notifications."), sectionId: self.section)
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
    let extended = ValuePromise(settings.extendedBackgroundNotifications, ignoreRepeated: true)
    let update: (Int, Bool) -> Void = { item, value in
        if item == 0 {
            settings.showFAQShortcut = value
            enabled.set(value)
            onFAQShortcutChanged()
        } else if item == 1 {
            settings.backgroundNotifications = value
            background.set(value)
        } else {
            settings.extendedBackgroundNotifications = value
            extended.set(value)
            if #available(iOS 16.2, *) {
                if value {
                    if ActivityAuthorizationInfo().areActivitiesEnabled && Activity<AstroLiveActivity>.activities.isEmpty {
                        do {
                            let _ = try Activity.request(attributes: AstroLiveActivity(), content: ActivityContent(state: AstroLiveActivity.ContentState(), staleDate: nil), pushType: nil)
                        } catch {
                            print("AstroGram Live Activity failed: \(error)")
                        }
                    }
                } else {
                    Task {
                        for activity in Activity<AstroLiveActivity>.activities {
                            await activity.end(nil, dismissalPolicy: .immediate)
                        }
                    }
                }
            }
        }
    }

    var tapCount = 0
    var openDevSettings: (() -> Void)?
    let header = AstroSettingsHeader(tapped: {
        tapCount += 1
        if tapCount == 10 {
            tapCount = 0
            openDevSettings?()
        }
    })
    let state = combineLatest(context.sharedContext.presentationData, enabled.get(), background.get(), extended.get())
    |> map { presentationData, enabled, background, extended -> (ItemListControllerState, (ItemListNodeState, (Int, Bool) -> Void)) in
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
            entries: [AstroSettingsEntry.faq(enabled), .background(background), .backgroundDescription, .extended(extended), .extendedDescription],
            style: .blocks,
            headerItem: header
        )
        return (controllerState, (listState, update))
    }
    let controller = ItemListController(context: context, state: state)
    openDevSettings = { [weak controller] in
        controller?.push(astroDevSettingsController(context: context))
    }
    return controller
}

private enum AstroDevEntry: ItemListNodeEntry {
    case standalone(Bool)
    case shared(Bool)
    case description

    var section: ItemListSectionId { return 0 }
    var stableId: Int {
        switch self { case .standalone: return 0; case .shared: return 1; case .description: return 2 }
    }
    static func <(lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }
    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let select = arguments as! (AstroStorageModeRequest) -> Void
        switch self {
        case let .standalone(selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: .glass, title: "Limited", style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { select(.standalone) })
        case let .shared(selected):
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: .glass, title: "Standalone", style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { select(.shared) })
        case .description:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Each mode keeps a separate copy. Restart AstroGram to switch."), sectionId: self.section)
        }
    }
}

private func astroDevSettingsController(context: AccountContext) -> ViewController {
    var present: ((ViewController) -> Void)?
    let select: (AstroStorageModeRequest) -> Void = { mode in
        let settings = AstroSettings()
        settings.storageModeRequest = mode
        guard settings.synchronize() else {
            present?(textAlertController(context: context, title: "Dev Settings", text: "The storage request could not be saved.", actions: [TextAlertAction(type: .defaultAction, title: "OK", action: {})]))
            return
        }
        present?(textAlertController(context: context, title: "Dev Settings", text: "Restart AstroGram to apply.", actions: [TextAlertAction(type: .defaultAction, title: "OK", action: {})]))
    }
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    let currentMode = support.flatMap { try? AstroStartupStorage.currentMode(applicationSupportURL: $0) }
    let state = context.sharedContext.presentationData
    |> map { presentationData -> (ItemListControllerState, (ItemListNodeState, (AstroStorageModeRequest) -> Void)) in
        let listData = ItemListPresentationData(presentationData)
        return (ItemListControllerState(presentationData: listData, title: .text("Dev Settings"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)), (ItemListNodeState(presentationData: listData, entries: [AstroDevEntry.standalone(currentMode == .standalone), .shared(currentMode == .shared), .description], style: .blocks), select))
    }
    let controller = ItemListController(context: context, state: state)
    present = { [weak controller] alert in controller?.present(alert, in: .window(.root)) }
    return controller
}
