import AccountContext
import AlertUI
import AstroSettings
import Display
import PresentationDataUtils

public func astroPresentReplyReminder(context: AccountContext, peerId: Int64, present: @escaping (ViewController) -> Void) {
    let reminder = AstroReplyReminder(accountId: context.account.id.int64, peerId: peerId)
    let scheduler = AstroReplyReminderScheduler.shared
    let strings = context.sharedContext.currentPresentationData.with { $0 }.strings
    let tr = AstroSettingsLanguage(languageCode: strings.astroSettingsLanguageCode).text
    let choices: [(String, AstroReplyReminder.Delay)] = [
        (tr("In an hour", "Через час"), .oneHour), (tr("In three hours", "Через три часа"), .threeHours), (tr("In 24 hours", "Через сутки"), .tomorrow)
    ]
    var actions = choices.map { title, delay in
        TextAlertAction(type: .defaultAction, title: title, action: {
            scheduler.schedule(reminder, delay: delay) { result in
                let message: String
                switch result {
                case .scheduled: message = tr("Reminder scheduled on this device.", "Напоминание установлено на этом устройстве.")
                case .denied: message = tr("Allow notifications for KyoGram in iOS Settings to schedule a reminder.", "Чтобы установить напоминание, разрешите уведомления KyoGram в настройках iOS.")
                case .unavailable: message = tr("The reminder could not be scheduled.", "Не удалось установить напоминание.")
                }
                present(textAlertController(context: context, title: nil, text: message, actions: [
                    TextAlertAction(type: .defaultAction, title: strings.Common_OK, action: {})
                ]))
            }
        })
    }
    actions.append(TextAlertAction(type: .destructiveAction, title: tr("Clear Reminder", "Удалить напоминание"), action: { scheduler.cancel(reminder) }))
    actions.append(TextAlertAction(type: .genericAction, title: strings.Common_Cancel, action: {}))
    present(textAlertController(context: context, title: tr("Remind Me to Reply", "Напомнить об ответе"), text: tr("One private reminder per chat. Its preview does not show the contact or messages.", "В каждом чате можно установить одно напоминание. В уведомлении не будет имени контакта и текста сообщений."), actions: actions, actionLayout: .vertical))
}
