import Foundation
import AccountContext
import AlertUI
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

private struct KyoAutoReplyState: Equatable {
    var enabled: Bool
    var text: String
    var repliedCount: Int
}

private struct KyoAutoReplyActions {
    let toggle: (Bool) -> Void
    let updateText: (String) -> Void
    let resetHistory: () -> Void
}

private enum KyoAutoReplyEntry: ItemListNodeEntry {
    case enable(Bool)
    case description
    case messageHeader
    case editor(String)
    case resetHistory(Int)

    var section: ItemListSectionId {
        switch self {
        case .enable, .description: return 0
        case .messageHeader, .editor: return 1
        case .resetHistory: return 2
        }
    }

    var stableId: Int {
        switch self {
        case .enable: return 0
        case .description: return 1
        case .messageHeader: return 2
        case .editor: return 3
        case .resetHistory: return 4
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let actions = arguments as! KyoAutoReplyActions
        switch self {
        case let .enable(enabled):
            return ItemListSwitchItem(
                presentationData: presentationData,
                systemStyle: kyoSettingsSystemStyle(),
                title: language.text("AutoReply.Enable", "Enable Auto-Responder", "Включить автоответчик"),
                value: enabled,
                maximumNumberOfLines: 0,
                sectionId: self.section,
                style: .blocks,
                updated: actions.toggle
            )
        case .description:
            return ItemListTextItem(
                presentationData: presentationData,
                text: .plain(language.text(
                    "AutoReply.Description",
                    "Automatically replies once per private chat on the first message or on a new calendar day (resets at 00:00 local time, even after a message at 23:59). Skips bots, groups, channels, secret chats and service messages. Never sends read receipts and honors Ghost Mode silent send.",
                    "Автоматически отвечает один раз в личном чате при первом сообщении или в новый календарный день (сброс в 00:00 по местному времени, даже если предыдущее сообщение было в 23:59). Пропускает ботов, группы, каналы, секретные чаты и служебные сообщения. Не отправляет отметки о прочтении и учитывает бесшумную отправку режима призрака."
                )),
                sectionId: self.section
            )
        case .messageHeader:
            return ItemListSectionHeaderItem(
                presentationData: presentationData,
                text: language.text("AutoReply.MessageHeader", "Reply Message", "Текст автоответчика"),
                sectionId: self.section
            )
        case let .editor(current):
            return ItemListMultilineInputItem(
                presentationData: presentationData,
                systemStyle: kyoSettingsSystemStyle(),
                text: current,
                placeholder: language.text("AutoReply.Placeholder", "For example: I’m away right now and will reply later.", "Например: сейчас не на связи, отвечу позже."),
                maxLength: ItemListMultilineInputItemTextLimit(value: KyoAutoReplyStore.characterLimit, display: true),
                sectionId: self.section,
                style: .blocks,
                textUpdated: actions.updateText,
                shouldUpdateText: { $0.count <= KyoAutoReplyStore.characterLimit }
            )
        case let .resetHistory(count):
            let title = language.text(
                "AutoReply.ResetHistory",
                "Reset Daily History ({0})",
                "Сбросить историю ответов ({0})",
                arguments: [String(count)]
            )
            return ItemListActionItem(
                presentationData: presentationData,
                systemStyle: kyoSettingsSystemStyle(),
                title: title,
                kind: count > 0 ? .destructive : .disabled,
                alignment: .natural,
                sectionId: self.section,
                style: .blocks,
                action: actions.resetHistory
            )
        }
    }
}

func kyoAutoReplyController(context: AccountContext) -> ViewController {
    let store = KyoAutoReplyStore.shared
    let accountId = context.account.id.int64
    var draftText = store.replyText(accountId: accountId)
    let statePromise = ValuePromise(
        KyoAutoReplyState(
            enabled: store.isEnabled(accountId: accountId),
            text: draftText,
            repliedCount: store.repliedPeerCount(accountId: accountId)
        ),
        ignoreRepeated: true
    )
    weak var controller: ItemListController?

    let refresh = {
        statePromise.set(
            KyoAutoReplyState(
                enabled: store.isEnabled(accountId: accountId),
                text: draftText,
                repliedCount: store.repliedPeerCount(accountId: accountId)
            )
        )
    }

    let actions = KyoAutoReplyActions(
        toggle: { value in
            let presentation = context.sharedContext.currentPresentationData.with { $0 }
            let language = KyoSettingsLanguage(strings: presentation.strings)
            let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
            if value && trimmed.isEmpty {
                let alert = textAlertController(
                    context: context,
                    title: language.text("AutoReply.EmptyTitle", "Enter a Reply Message", "Введите текст ответа"),
                    text: language.text("AutoReply.EmptyBody", "Write the message you want to send before enabling Auto-Responder.", "Сначала укажите текст, который будет отправляться автоматически."),
                    actions: [TextAlertAction(type: .defaultAction, title: presentation.strings.Common_OK, action: {})]
                )
                controller?.present(alert, in: .window(.root))
                refresh()
                return
            }
            if value {
                _ = store.setReplyText(draftText, accountId: accountId)
            }
            store.setEnabled(value, accountId: accountId)
            refresh()
        },
        updateText: { value in
            draftText = value
            refresh()
        },
        resetHistory: {
            let count = store.repliedPeerCount(accountId: accountId)
            guard count > 0 else { return }
            let presentation = context.sharedContext.currentPresentationData.with { $0 }
            let language = KyoSettingsLanguage(strings: presentation.strings)
            let alert = textAlertController(
                context: context,
                title: language.text("AutoReply.ResetConfirmTitle", "Reset Auto-Responder History?", "Сбросить историю автоответчика?"),
                text: language.text("AutoReply.ResetConfirmBody", "People who already received a reply today will receive it again on their next new message.", "Люди, уже получившие ответ сегодня, снова получат его при следующем новом сообщении."),
                actions: [
                    TextAlertAction(type: .genericAction, title: presentation.strings.Common_Cancel, action: {}),
                    TextAlertAction(type: .destructiveAction, title: language.text("AutoReply.ResetAction", "Reset", "Сбросить"), action: {
                        _ = store.clearHistory(accountId: accountId)
                        refresh()
                    })
                ]
            )
            controller?.present(alert, in: .window(.root))
        }
    )

    let signal = combineLatest(context.sharedContext.presentationData, statePromise.get())
    |> map { presentationData, current -> (ItemListControllerState, (ItemListNodeState, KyoAutoReplyActions)) in
        let presentation = ItemListPresentationData(presentationData)
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let saveButton = ItemListNavigationButton(
            content: .text(presentationData.strings.Common_Done),
            style: .bold,
            enabled: true,
            action: {
                let saved = store.setReplyText(draftText, accountId: accountId)
                guard saved else {
                    let error = textAlertController(
                        context: context,
                        title: nil,
                        text: language.text("AutoReply.SaveError", "The reply message could not be saved. Keep it within 1,024 characters.", "Не удалось сохранить текст. Максимум — 1024 символа."),
                        actions: [TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})]
                    )
                    controller?.present(error, in: .window(.root))
                    return
                }
                if draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && store.isEnabled(accountId: accountId) {
                    store.setEnabled(false, accountId: accountId)
                }
                _ = (controller?.navigationController as? NavigationController)?.popViewController(animated: true)
            }
        )
        let entries: [KyoAutoReplyEntry] = [
            .enable(current.enabled),
            .description,
            .messageHeader,
            .editor(current.text),
            .resetHistory(current.repliedCount)
        ]
        let controllerState = ItemListControllerState(
            presentationData: presentation,
            title: .text(language.text("Settings.AutoReply", "Auto-Responder", "Автоответчик")),
            leftNavigationButton: nil,
            rightNavigationButton: saveButton,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back)
        )
        return (controllerState, (ItemListNodeState(presentationData: presentation, entries: entries, style: .blocks), actions))
    }

    let result = ItemListController(context: context, state: signal)
    controller = result
    return result
}
