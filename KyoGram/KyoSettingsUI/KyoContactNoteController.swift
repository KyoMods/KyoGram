import Foundation
import AccountContext
import AlertUI
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

private enum KyoContactNoteEntry: ItemListNodeEntry {
    case editor(String, placeholder: String)
    case explanation(String)

    var stableId: Int {
        switch self {
        case .editor: return 0
        case .explanation: return 1
        }
    }

    var section: ItemListSectionId { return 0 }
    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        switch self {
        case let .editor(current, placeholder):
            let changed = arguments as! (String) -> Void
            return ItemListMultilineInputItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), text: current, placeholder: placeholder, maxLength: ItemListMultilineInputItemTextLimit(value: KyoContactNotes.characterLimit, display: true), sectionId: self.section, style: .blocks, textUpdated: changed, shouldUpdateText: { $0.count <= KyoContactNotes.characterLimit })
        case let .explanation(text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        }
    }
}

public func kyoContactNoteController(context: AccountContext, peerId: Int64) -> ViewController {
    let store = KyoContactNotes()
    let accountId = context.account.id.int64
    return kyoLocalTextEditor(
        context: context,
        strings: { language in
            (
                title: language.text("ContactNote.LocalContactNote", "Local Contact Note", "Личная заметка о контакте"),
                placeholder: language.text("ContactNote.PrivateNote", "Private note", "Личная заметка"),
                explanation: language.text("ContactNote.SavedOnlyOnThisDeviceFor", "Saved only on this device for this account, not in Telegram. Clear the field and tap Done to remove the note.", "Заметка хранится только на этом устройстве для текущего аккаунта, а не в Telegram. Чтобы удалить её, очистите поле и нажмите «Готово»."),
                saveError: language.text("ContactNote.TheLocalNoteCouldNotBe", "The local note could not be saved.", "Не удалось сохранить заметку на устройстве.")
            )
        },
        initialText: store.note(accountId: accountId, peerId: peerId),
        save: { store.save($0, accountId: accountId, peerId: peerId) }
    )
}

func kyoQuickRepliesController(context: AccountContext) -> ViewController {
    let store = KyoQuickReplies()
    let accountId = context.account.id.int64
    return kyoLocalTextEditor(
        context: context,
        strings: { language in
            (
                title: language.text("ContactNote.QuickReplies", "Quick Replies", "Быстрые ответы"),
                placeholder: language.text("ContactNote.OnePhrasePerLine", "One phrase per line", "Одна фраза на строку"),
                explanation: language.text("ContactNote.WriteOnePhrasePerLineUp", "Save up to 8 phrases, one per line. In a chat, touch and hold a message, then choose Insert Saved Phrase. It appears in the text field; you decide whether to send.", "Сохраните до 8 фраз, каждую с новой строки. В чате зажмите сообщение и выберите «Вставить сохранённую фразу». Она появится в поле ввода. Отправляете её вы."),
                saveError: language.text("ContactNote.UseUpTo8PhrasesWith", "Use up to 8 phrases with at most 120 characters each.", "Можно добавить до 8 фраз, не более 120 символов в каждой.")
            )
        },
        initialText: store.editableText(accountId: accountId),
        save: { store.save($0, accountId: accountId) }
    )
}

private func kyoLocalTextEditor(
    context: AccountContext,
    strings: @escaping (KyoSettingsLanguage) -> (title: String, placeholder: String, explanation: String, saveError: String),
    initialText: String,
    save: @escaping (String) -> Bool
) -> ViewController {
    var draft = initialText
    let text = ValuePromise(draft, ignoreRepeated: true)
    weak var controller: ItemListController?
    let changed: (String) -> Void = { value in
        draft = value
        text.set(value)
    }
    let state = combineLatest(context.sharedContext.presentationData, text.get())
    |> map { presentationData, value -> (ItemListControllerState, (ItemListNodeState, (String) -> Void)) in
        let presentation = ItemListPresentationData(presentationData)
        let localized = strings(KyoSettingsLanguage(strings: presentationData.strings))
        let done = ItemListNavigationButton(content: .text(presentationData.strings.Common_Done), style: .bold, enabled: true, action: {
            guard save(draft) else {
                let error = textAlertController(context: context, title: nil, text: localized.saveError, actions: [
                    TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                ])
                controller?.present(error, in: .window(.root))
                return
            }
            _ = (controller?.navigationController as? NavigationController)?.popViewController(animated: true)
        })
        let controllerState = ItemListControllerState(presentationData: presentation, title: .text(localized.title), leftNavigationButton: nil, rightNavigationButton: done, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let list = ItemListNodeState(presentationData: presentation, entries: [KyoContactNoteEntry.editor(value, placeholder: localized.placeholder), .explanation(localized.explanation)], style: .blocks)
        return (controllerState, (list, changed))
    }
    let result = ItemListController(context: context, state: state)
    controller = result
    return result
}
