import Foundation
import UIKit
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore

private struct AstroLocalSendActivityActions {
    let setEnabled: (Bool) -> Void
    let clear: () -> Void
}

private enum AstroLocalSendActivityEntry: ItemListNodeEntry {
    case consent(Bool)
    case method
    case summary(AstroLocalSendDays.Summary)
    case clear

    var section: ItemListSectionId { self.stableId < 2 ? 0 : 1 }

    var stableId: Int {
        switch self {
        case .consent: return 0
        case .method: return 1
        case .summary: return 2
        case .clear: return 3
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let actions = arguments as! AstroLocalSendActivityActions
        switch self {
        case let .consent(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Keep Local Activity", value: enabled, sectionId: self.section, style: .blocks, updated: actions.setEnabled)
        case .method:
            return ItemListTextItem(presentationData: presentationData, text: .plain("An active day is a UTC send date for at least one of your ordinary texts confirmed on this device in a confirmed unprotected private chat. Only active days are kept for this account, without message text, contacts, message counts or history from other devices. Turning this off clears your stats."), sectionId: self.section)
        case let .summary(summary):
            let text = """
            Active days in the last 30 (including today): \(summary.activeDays)
            Current streak (days): \(summary.currentStreak)
            Longest streak in the last 30 days: \(summary.longestStreak)
            """
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        case .clear:
            return ItemListActionItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Clear Local Activity", kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: actions.clear)
        }
    }
}

func astroLocalSendActivityController(context: AccountContext) -> ViewController {
    // Update the UTC window after returning to the app without starting timers
    // or doing any background work.
    let dateChanged: Signal<Bool, NoError> = Signal { subscriber in
        let names = [UIApplication.didBecomeActiveNotification, UIApplication.significantTimeChangeNotification]
        let observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                subscriber.putNext(true)
            }
        }
        subscriber.putNext(true)
        return ActionDisposable {
            for observer in observers {
                NotificationCenter.default.removeObserver(observer)
            }
        }
    }

    var present: ((ViewController) -> Void)?
    let actions = AstroLocalSendActivityActions(
        setEnabled: { enabled in
            let _ = astroSetLocalSendDaysEnabled(account: context.account, enabled: enabled).startStandalone()
        },
        clear: {
            let strings = context.sharedContext.currentPresentationData.with { $0 }.strings
            present?(textAlertController(context: context, title: "Clear Local Activity?", text: "This clears the saved active days for this account on this device. It does not change any messages.", actions: [
                TextAlertAction(type: .genericAction, title: strings.Common_Cancel, action: {}),
                TextAlertAction(type: .destructiveAction, title: "Clear", action: {
                    let _ = astroClearLocalSendDays(account: context.account).startStandalone()
                })
            ]))
        }
    )
    let state = combineLatest(context.sharedContext.presentationData, astroLocalSendDays(account: context.account), dateChanged)
    |> deliverOnMainQueue
    |> map { presentationData, days, _ -> (ItemListControllerState, (ItemListNodeState, AstroLocalSendActivityActions)) in
        let data = ItemListPresentationData(presentationData)
        let controller = ItemListControllerState(presentationData: data, title: .text("My Local Activity"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        var entries: [AstroLocalSendActivityEntry] = [.consent(days != nil), .method]
        if let days {
            entries.append(.summary(days.summary(on: Date())))
            entries.append(.clear)
        }
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), actions))
    }
    let controller = ItemListController(context: context, state: state)
    present = { [weak controller] alert in controller?.present(alert, in: .window(.root)) }
    return controller
}
