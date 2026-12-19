import AccountContext
import AlertUI
import AstroSettings
import Display
import PresentationDataUtils

public func astroPresentReplyReminder(context: AccountContext, peerId: Int64, present: @escaping (ViewController) -> Void) {
    let reminder = AstroReplyReminder(accountId: context.account.id.int64, peerId: peerId)
    let scheduler = AstroReplyReminderScheduler.shared
    let strings = context.sharedContext.currentPresentationData.with { $0 }.strings
    let choices: [(String, AstroReplyReminder.Delay)] = [
        ("In an hour", .oneHour), ("In three hours", .threeHours), ("In 24 hours", .tomorrow)
    ]
    var actions = choices.map { title, delay in
        TextAlertAction(type: .defaultAction, title: title, action: {
            scheduler.schedule(reminder, delay: delay) { result in
                let message: String
                switch result {
                case .scheduled: message = "Reminder scheduled on this device."
                case .denied: message = "Allow notifications for AstroGram in iOS Settings to schedule a reminder."
                case .unavailable: message = "The reminder could not be scheduled."
                }
                present(textAlertController(context: context, title: nil, text: message, actions: [
                    TextAlertAction(type: .defaultAction, title: strings.Common_OK, action: {})
                ]))
            }
        })
    }
    actions.append(TextAlertAction(type: .destructiveAction, title: "Clear Reminder", action: { scheduler.cancel(reminder) }))
    actions.append(TextAlertAction(type: .genericAction, title: strings.Common_Cancel, action: {}))
    present(textAlertController(context: context, title: "Remind Me to Reply", text: "One private reminder per chat. Its preview does not show the contact or messages.", actions: actions, actionLayout: .vertical))
}
