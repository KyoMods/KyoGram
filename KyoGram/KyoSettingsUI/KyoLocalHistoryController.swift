import Foundation
import UIKit
import AccountContext
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

private struct KyoHistoryViewerEntry: ItemListNodeEntry {
    let stableId: Int
    let section: ItemListSectionId
    let text: String
    let isFaded: Bool

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let content: ItemListTextItemText
        if let context = arguments as? AccountContext {
            let colors = presentationData.theme.list
            content = .custom(context: context, string: NSAttributedString(string: self.text, attributes: [
                .foregroundColor: self.isFaded ? colors.itemSecondaryTextColor : colors.itemPrimaryTextColor,
                .font: Font.regular(15.0)
            ]))
        } else {
            content = .plain(self.text)
        }
        return ItemListTextItem(presentationData: presentationData, text: content, sectionId: self.section)
    }
}

func kyoLocalHistoryController(context: AccountContext) -> ViewController {
    let archive = KyoLocalMessageHistory.shared
    let accountId = context.account.id.int64
    let archiveOptInChanges = Signal<Void, NoError> { subscriber in
        let observation = NotificationCenter.default.addObserver(forName: KyoLocalMessageHistory.settingsDidChange, object: nil, queue: nil) { notification in
            if (notification.userInfo?["accountId"] as? Int64) == accountId {
                subscriber.putNext(())
            }
        }
        subscriber.putNext(())
        return ActionDisposable { NotificationCenter.default.removeObserver(observation) }
    }
    let verified = combineLatest(archiveOptInChanges, context.sharedContext.applicationBindings.applicationInForeground)
    |> mapToSignal { _, foreground -> Signal<[KyoHistoryEntry], NoError> in
        guard foreground, let generation = archive.activeGeneration(accountId: accountId) else { return .single([]) }
        let pending = archive.entries(accountId: accountId, generation: generation)
        guard !pending.isEmpty else { return .single([]) }
        let peerIds = Set(pending.map { EnginePeer.Id($0.key.peerId) })
        let ids = Set(pending.map { entry in
            EngineMessage.Id(peerId: EnginePeer.Id(entry.key.peerId), namespace: Namespaces.Message.Cloud, id: entry.key.messageId)
        })
        let keys: [EngineRawPostboxViewKey] = peerIds.flatMap { [.basicPeer($0), .cachedPeerData(peerId: $0)] } + [.messages(ids)]
        return context.account.postbox.combinedView(keys: keys)
        |> mapToSignal { _ in
            return context.account.postbox.transaction { transaction -> [KyoHistoryEntry] in
                let current = archive.entries(accountId: accountId, generation: generation)
                let eligiblePeers = Set(peerIds.filter { kyoHistoryAllowsPeer(transaction: transaction, peerId: $0) })
                let ineligiblePeers = peerIds.subtracting(eligiblePeers)
                for peerId in ineligiblePeers {
                    archive.forgetChat(peerId: peerId.toInt64(), accountId: accountId, generation: generation)
                }
                return current.filter { entry in
                    let peerId = EnginePeer.Id(entry.key.peerId)
                    let id = EngineMessage.Id(peerId: peerId, namespace: Namespaces.Message.Cloud, id: entry.key.messageId)
                    guard ids.contains(id), eligiblePeers.contains(peerId) else { return false }
                    if let message = transaction.getMessage(id), !kyoHistoryAllowsText(message) {
                        archive.forgetMessages(keys: [entry.key], accountId: accountId, generation: generation)
                        return false
                    }
                    return true
                }
            }
        }
    }
    let state = combineLatest(context.sharedContext.presentationData, verified)
    |> map { presentationData, archived -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let presentation = ItemListPresentationData(presentationData)
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let heading = presentationData.strings.kyoLocalizedText("LocalHistory.LocalMessageHistory", "Local Message History", "Локальная история сообщений")
        let controller = ItemListControllerState(presentationData: presentation, title: .text(heading.text), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        var rows: [KyoHistoryViewerEntry] = []
        let records = archive.isEnabled(accountId: accountId) ? archived : []
        let fadeDeleted = KyoChatOptions().contains(.fadeDeletedHistory, accountId: context.account.peerId.toInt64())
        let dateFormat = DateFormatter()
        dateFormat.locale = Locale(identifier: heading.languageTag)
        dateFormat.dateStyle = .medium
        dateFormat.timeStyle = .short
        for kind in [KyoHistoryEntry.Kind.previousEdit, .deletedByYou, .deleted] {
            let items = records.filter { $0.kind == kind }
            guard !items.isEmpty else { continue }
            let section: ItemListSectionId
            let label: String
            switch kind {
            case .previousEdit: (section, label) = (0, language.text("LocalHistory.EarlierEdits", "Earlier edits", "Предыдущие версии"))
            case .deletedByYou: (section, label) = (1, language.text("LocalHistory.DeletedByYouOnThisDevice", "Deleted by you on this device", "Удалено вами на этом устройстве"))
            case .deleted: (section, label) = (2, language.text("LocalHistory.OtherDeletions", "Other deletions", "Другие удалённые сообщения"))
            }
            rows.append(KyoHistoryViewerEntry(stableId: rows.count, section: section, text: label, isFaded: false))
            for item in items {
                let text = "\(item.chatTitle) · \(dateFormat.string(from: item.capturedAt))\n\(item.text)"
                rows.append(KyoHistoryViewerEntry(stableId: rows.count, section: section, text: text, isFaded: kind != .previousEdit && fadeDeleted))
            }
        }
        if rows.isEmpty {
            rows.append(KyoHistoryViewerEntry(stableId: 0, section: 0, text: language.text("LocalHistory.NoEligibleMessageEditsOrDeletions", "No eligible message edits or deletions are saved on this device.", "На этом устройстве нет сохранённых правок или удалённых сообщений."), isFaded: true))
        }
        let list = ItemListNodeState(presentationData: presentation, entries: rows, style: .blocks)
        return (controller, (list, context))
    }
    return ItemListController(context: context, state: state)
}
