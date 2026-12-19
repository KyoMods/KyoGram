import Foundation
import AccountContext
import AlertUI
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

private enum AstroContactNoteEntry: ItemListNodeEntry {
    case editor(String)
    case explanation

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
        case let .editor(current):
            let changed = arguments as! (String) -> Void
            return ItemListMultilineInputItem(presentationData: presentationData, systemStyle: .glass, text: current, placeholder: "Private note", maxLength: ItemListMultilineInputItemTextLimit(value: AstroContactNotes.characterLimit, display: true), sectionId: self.section, style: .blocks, textUpdated: changed, shouldUpdateText: { $0.count <= AstroContactNotes.characterLimit })
        case .explanation:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Saved only on this device for this account, not in Telegram. Clear the field and tap Done to remove the note."), sectionId: self.section)
        }
    }
}

public func astroContactNoteController(context: AccountContext, peerId: Int64) -> ViewController {
    let store = AstroContactNotes()
    let accountId = context.account.id.int64
    var draft = store.note(accountId: accountId, peerId: peerId)
    let text = ValuePromise(draft, ignoreRepeated: true)
    weak var controller: ItemListController?
    let changed: (String) -> Void = { value in
        draft = value
        text.set(value)
    }
    let state = combineLatest(context.sharedContext.presentationData, text.get())
    |> map { presentationData, value -> (ItemListControllerState, (ItemListNodeState, (String) -> Void)) in
        let presentation = ItemListPresentationData(presentationData)
        let done = ItemListNavigationButton(content: .text(presentationData.strings.Common_Done), style: .bold, enabled: true, action: {
            guard store.save(draft, accountId: accountId, peerId: peerId) else {
                let error = textAlertController(context: context, title: nil, text: "The local note could not be saved.", actions: [
                    TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                ])
                controller?.present(error, in: .window(.root))
                return
            }
            _ = (controller?.navigationController as? NavigationController)?.popViewController(animated: true)
        })
        let controllerState = ItemListControllerState(presentationData: presentation, title: .text("Local Contact Note"), leftNavigationButton: nil, rightNavigationButton: done, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let list = ItemListNodeState(presentationData: presentation, entries: [AstroContactNoteEntry.editor(value), .explanation], style: .blocks)
        return (controllerState, (list, changed))
    }
    let result = ItemListController(context: context, state: state)
    controller = result
    return result
}
