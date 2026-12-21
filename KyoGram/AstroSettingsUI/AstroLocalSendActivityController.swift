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
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let actions = arguments as! AstroLocalSendActivityActions
        switch self {
        case let .consent(enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: language.text("LocalActivity.KeepLocalActivity", "Count days when I send messages", "Считать дни, когда я отправляю сообщения"), value: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: actions.setEnabled)
        case .method:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("LocalActivity.AnActiveDayIsAUtc", "See how many days you sent messages in the last 30 days and how long your streak lasted. A day counts if you send an ordinary text from this device in an unprotected private chat. Only dates (UTC) are saved for this account, never text, contacts or message counts. Turning it off deletes the dates.", "Показывает, в сколько дней за последние 30 вы отправляли сообщения и сколько дней подряд писали. День засчитывается, если вы отправили обычное текстовое сообщение с этого устройства в незащищённом личном чате. Сохраняются только даты по UTC для этого аккаунта, без текстов, контактов и числа сообщений. При отключении даты удаляются.")), sectionId: self.section)
        case let .summary(summary):
            let text = language.text("LocalActivity.Summary",
                "Active days in the last 30 (including today): {0}\nCurrent streak (days): {1}\nLongest streak in the last 30 days: {2}",
                "Активных дней за последние 30, включая сегодня: {0}\nТекущая серия (дней): {1}\nСамая длинная серия за последние 30 дней: {2}",
                arguments: [String(summary.activeDays), String(summary.currentStreak), String(summary.longestStreak)])
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        case .clear:
            return ItemListActionItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: language.text("LocalActivity.ClearLocalActivity", "Clear Local Activity", "Очистить статистику"), kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: actions.clear)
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
            let language = AstroSettingsLanguage(strings: strings)
            present?(textAlertController(context: context, title: language.text("LocalActivity.ClearLocalActivity2", "Clear Local Activity?", "Очистить статистику?"), text: language.text("LocalActivity.ThisClearsTheSavedActiveDays", "This clears the saved active days for this account on this device. It does not change any messages.", "Сохранённые дни активности этого аккаунта будут удалены с устройства. Сообщения останутся без изменений."), actions: [
                TextAlertAction(type: .genericAction, title: strings.Common_Cancel, action: {}),
                TextAlertAction(type: .destructiveAction, title: language.text("LocalActivity.Clear", "Clear", "Очистить"), action: {
                    let _ = astroClearLocalSendDays(account: context.account).startStandalone()
                })
            ]))
        }
    )
    let state = combineLatest(context.sharedContext.presentationData, astroLocalSendDays(account: context.account), dateChanged)
    |> deliverOnMainQueue
    |> map { presentationData, days, _ -> (ItemListControllerState, (ItemListNodeState, AstroLocalSendActivityActions)) in
        let data = ItemListPresentationData(presentationData)
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let controller = ItemListControllerState(presentationData: data, title: .text(language.text("LocalActivity.MyLocalActivity", "My Message-Sending Statistics", "Моя статистика отправок")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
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
