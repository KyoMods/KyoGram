import Foundation
import AccountContext
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramUIPreferences

private struct KyoPrivacyActions {
    let update: (Int, Bool) -> Void
    let editStopWords: (String) -> Void
}

private struct KyoPrivacyEntry: ItemListNodeEntry {
    let stableId: Int
    let title: String
    let value: Bool
    let enabled: Bool
    var editableText: String? = nil

    var section: ItemListSectionId {
        if self.stableId == 19 { return 2 }
        return self.stableId >= 16 ? 1 : 0
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        if self.stableId == 0 || self.stableId == 7 || self.stableId == 10 || self.stableId == 14 || self.stableId == 16 {
            return ItemListTextItem(presentationData: presentationData, text: .plain(self.title), sectionId: self.section)
        }
        let actions = arguments as! KyoPrivacyActions
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        if let editableText {
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: NSAttributedString(string: ""), text: editableText, placeholder: language.text("Privacy.WordsOrPhrasesSeparatedByCommas", "Words or phrases, separated by commas", "Слова или фразы через запятую"), type: .regular(capitalization: false, autocorrection: false), returnKeyType: .done, clearType: .always, maxLength: 1024, sectionId: self.section, textUpdated: actions.editStopWords, action: { actions.update(18, true) })
        }
        if self.stableId == 18 {
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: self.title, enabled: self.enabled, label: "", sectionId: self.section, style: .blocks, action: { actions.update(18, true) })
        }
        if self.stableId == 19 {
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: self.title, label: "Telegram", sectionId: self.section, style: .blocks, action: { actions.update(19, true) })
        }
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: self.title, value: self.value, enabled: self.enabled, sectionId: self.section, style: .blocks, updated: { actions.update(self.stableId, $0) })
    }
}

func kyoPrivacySettingsController(context: AccountContext) -> ViewController {
    let accountId = context.account.peerId.toInt64()
    let privacy = KyoPrivacySettings(accountId: accountId)
    let change: Signal<Bool, NoError> = Signal { subscriber in
        let observation = NotificationCenter.default.addObserver(forName: KyoPrivacySettings.publicationDidChange, object: nil, queue: nil) { notification in
            if (notification.object as? NSNumber)?.int64Value == accountId {
                subscriber.putNext(true)
            }
        }
        subscriber.putNext(true)
        return ActionDisposable {
            NotificationCenter.default.removeObserver(observation)
        }
    }
    var stopWordDraft = privacy.privateChatStopWords.joined(separator: ", ")
    let stopWords = ValuePromise(stopWordDraft, ignoreRepeated: true)
    let editStopWords: (String) -> Void = { value in
        stopWordDraft = value
        stopWords.set(value)
    }
    weak var owner: ItemListController?
    let update: (Int, Bool) -> Void = { item, value in
        switch item {
        case 1:
            privacy.ghostMode = value
        case 2:
            privacy.suppressTyping = value
        case 3:
            privacy.suppressRecording = value
        case 4:
            privacy.suppressUploading = value
        case 5:
            privacy.suppressAutomaticRead = value
        case 6:
            privacy.confirmManualRead = value
        case 8:
            if value || privacy.silentSend == .ghostOnly {
                privacy.silentSend = value ? .ghostOnly : .never
            }
        case 9:
            if value || privacy.silentSend == .always {
                privacy.silentSend = value ? .always : .never
            }
        case 11:
            privacy.hidePhoneInSettings = value
        case 12:
            let _ = updateKyoNotificationDisplaySettings(engine: context.engine, hideRecipientAccount: value).startStandalone()
        case 13:
            privacy.markPrivateChatReadAfterReply = value
        case 15:
            privacy.requireWebWarnings = value
        case 18:
            privacy.setPrivateChatStopWords(stopWordDraft)
            editStopWords(privacy.privateChatStopWords.joined(separator: ", "))
        case 19:
            owner?.push(context.sharedContext.makeLastSeenPrivacyController(context: context))
        default:
            break
        }
    }
    let actions = KyoPrivacyActions(update: update, editStopWords: editStopWords)
    let state = combineLatest(context.sharedContext.presentationData, change, kyoNotificationDisplaySettings(engine: context.engine), stopWords.get())
    |> deliverOnMainQueue
    |> map { presentationData, _, hideRecipientAccount, stopWordDraft -> (ItemListControllerState, (ItemListNodeState, KyoPrivacyActions)) in
        let data = ItemListPresentationData(presentationData)
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let controller = ItemListControllerState(presentationData: data, title: .text(language.text("Privacy.GhostMode", "Ghost Mode", "Режим призрака")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let ghost = privacy.ghostMode
        let entries = [
            KyoPrivacyEntry(stableId: 0, title: language.text("Privacy.TheseSettingsApplyToThisAccount", "These settings apply to this account on this app. They do not change message delivery. To exempt a private chat from Ghost Mode, use its chat-list menu. Individual switches still apply. A previously shared indicator may take a moment to disappear.", "Настройки действуют только для этого аккаунта в KyoGram и не меняют доставку сообщений. Чтобы добавить личный чат в исключения режима призрака, откройте его меню в списке чатов. Отдельные настройки продолжат действовать. Уже показанный статус может исчезнуть не сразу."), value: false, enabled: false),
            KyoPrivacyEntry(stableId: 1, title: language.text("Privacy.GhostMode", "Ghost Mode", "Режим призрака"), value: ghost, enabled: true),
            KyoPrivacyEntry(stableId: 2, title: language.text("Privacy.HideTypingIndicator", "Hide Typing Indicator", "Скрывать статус «Печатает»"), value: ghost || privacy.suppressTyping, enabled: !ghost),
            KyoPrivacyEntry(stableId: 3, title: language.text("Privacy.HideRecordingIndicator", "Hide Recording Indicator", "Скрывать статус записи"), value: ghost || privacy.suppressRecording, enabled: !ghost),
            KyoPrivacyEntry(stableId: 4, title: language.text("Privacy.HideUploadIndicator", "Hide Upload Indicator", "Скрывать статус отправки файлов"), value: ghost || privacy.suppressUploading, enabled: !ghost),
            KyoPrivacyEntry(stableId: 5, title: language.text("Privacy.KeepPrivateChatsUnreadByDefault", "Keep Private Chats Unread by Default", "Оставлять личные чаты непрочитанными"), value: !privacy.automaticallyReadsPrivateChats, enabled: !ghost),
            KyoPrivacyEntry(stableId: 6, title: language.text("Privacy.ConfirmMarkReadThroughHere", "Confirm “Mark this and earlier messages as read”", "Спрашивать перед отметкой «Отметить это и предыдущие как прочитанные»"), value: privacy.confirmManualRead, enabled: true),
            KyoPrivacyEntry(stableId: 7, title: language.text("Privacy.UseMarkReadThroughHereIn", "Use Mark this and earlier messages as read in a private message’s menu to send a read receipt. This does not change secret chats, groups, chat-list swipe actions, or reads on other devices.", "Чтобы отправить отметку о прочтении, в меню сообщения в личном чате выберите «Отметить это и предыдущие как прочитанные». Настройка не влияет на секретные чаты, группы, свайпы в списке чатов и прочтение на других устройствах."), value: false, enabled: false),
            KyoPrivacyEntry(stableId: 8, title: language.text("Privacy.SendWithoutSoundInGhostMode", "Send Without Sound in Ghost Mode", "Отправлять без звука в режиме призрака"), value: privacy.silentSend == .ghostOnly, enabled: true),
            KyoPrivacyEntry(stableId: 9, title: language.text("Privacy.AlwaysSendWithoutSound", "Always Send Without Sound", "Всегда отправлять без звука"), value: privacy.silentSend == .always, enabled: true),
            KyoPrivacyEntry(stableId: 10, title: language.text("Privacy.SendingWithoutSoundUsesTelegramS", "Sending without sound uses Telegram’s muted delivery in supported chats. Scheduling remains available from Telegram’s existing Send menu when the chat supports it.", "Сообщения доставляются без звука в чатах, где Telegram это поддерживает. Там же в меню отправки можно запланировать сообщение."), value: false, enabled: false),
            KyoPrivacyEntry(stableId: 11, title: language.text("Privacy.HideMyNumberInSettings", "Hide My Number in Settings", "Скрывать мой номер в настройках"), value: privacy.hidePhoneInSettings, enabled: true),
            KyoPrivacyEntry(stableId: 12, title: language.text("Privacy.HideAccountNameInNewNotifications", "Hide Account Name in New Notifications", "Скрывать имя аккаунта в новых уведомлениях"), value: hideRecipientAccount, enabled: true),
            KyoPrivacyEntry(stableId: 13, title: language.text("Privacy.MarkPrivateChatsReadAfterReplying", "Mark Private Chats Read After Replying", "Отмечать личный чат прочитанным после ответа"), value: privacy.markPrivateChatReadAfterReply, enabled: true),
            KyoPrivacyEntry(stableId: 14, title: language.text("Privacy.OnceTelegramDeliversAnOrdinaryReply", "Once Telegram delivers an ordinary reply, send a read receipt through the message you replied to. Scheduled replies and secret chats are unchanged.", "Когда Telegram доставит ваш ответ, сообщения до того, на которое вы ответили, будут отмечены прочитанными. Это не касается отложенных ответов и секретных чатов."), value: false, enabled: false),
            KyoPrivacyEntry(stableId: 15, title: language.text("Privacy.WarnBeforeHttpLinksAndMini", "Warn Before HTTP Links and Mini Apps", "Предупреждать при открытии HTTP-ссылок и мини-приложений"), value: privacy.requireWebWarnings, enabled: true),
            KyoPrivacyEntry(stableId: 16, title: language.text("Privacy.StopWordsHideMatchingIncomingText", "Stop words hide matching incoming text in ordinary private chat history on this device. They do not delete messages or change search, notifications, or other devices. Reopen an existing chat after saving. Clear and save to turn filtering off.", "Стоп-слова скрывают входящие сообщения с указанным текстом в обычных личных чатах на этом устройстве. Сообщения не удаляются, поиск и уведомления не меняются. После сохранения откройте чат заново. Чтобы отключить фильтр, очистите список и сохраните его."), value: false, enabled: false),
            KyoPrivacyEntry(stableId: 17, title: "", value: false, enabled: true, editableText: stopWordDraft),
            KyoPrivacyEntry(stableId: 18, title: language.text("Privacy.SavePrivateChatStopWords", "Save Private Chat Stop Words", "Сохранить стоп-слова для личных чатов"), value: false, enabled: true),
            KyoPrivacyEntry(stableId: 19, title: presentationData.strings.PrivacySettings_LastSeen, value: false, enabled: true)
        ]
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), actions))
    }
    let controller = ItemListController(context: context, state: state)
    owner = controller
    return controller
}
