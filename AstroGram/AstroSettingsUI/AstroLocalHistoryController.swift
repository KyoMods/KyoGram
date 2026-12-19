import Foundation
import UIKit
import AccountContext
import AstroSettings
import Display
import ItemListUI
import Postbox
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

private struct AstroHistoryViewerEntry: ItemListNodeEntry {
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

func astroLocalHistoryController(context: AccountContext) -> ViewController {
    let archive = AstroLocalMessageHistory.shared
    let accountId = context.account.id.int64
    let pending = archive.entries(accountId: accountId)
    let verified = context.account.postbox.transaction { transaction -> [AstroHistoryEntry] in
        return pending.filter { entry in
            let peerId = PeerId(entry.key.peerId)
            guard let peer = transaction.getPeer(peerId), !peer.isCopyProtectionEnabled, !peer.hasSensitiveContent(platform: "ios") else { return false }
            if peerId.namespace == Namespaces.Peer.CloudUser {
                guard let data = transaction.getPeerCachedData(peerId: peerId) as? CachedUserData,
                      !data.flags.contains(.copyProtectionEnabled), !data.flags.contains(.myCopyProtectionEnabled) else { return false }
            }
            if let message = transaction.getMessage(MessageId(peerId: peerId, namespace: Namespaces.Message.Cloud, id: entry.key.messageId)) {
                if message.isCopyProtected() || message.containsSecretMedia || message.restrictedContentAttribute != nil ||
                    message.attributes.contains(where: { $0 is AutoremoveTimeoutMessageAttribute || $0 is AutoclearTimeoutMessageAttribute }) {
                    return false
                }
            }
            return true
        }
    }
    let state = combineLatest(context.sharedContext.presentationData, verified)
    |> map { presentationData, archived -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let presentation = ItemListPresentationData(presentationData)
        let controller = ItemListControllerState(presentationData: presentation, title: .text("Local Message History"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        var rows: [AstroHistoryViewerEntry] = []
        let records = archive.isEnabled(accountId: accountId) ? archived : []
        let fadeDeleted = AstroChatOptions().contains(.fadeDeletedHistory, accountId: context.account.peerId.toInt64())
        let dateFormat = DateFormatter()
        dateFormat.dateStyle = .medium
        dateFormat.timeStyle = .short
        for kind in [AstroHistoryEntry.Kind.previousEdit, .deleted] {
            let items = records.filter { $0.kind == kind }
            guard !items.isEmpty else { continue }
            let section: ItemListSectionId = kind == .deleted ? 1 : 0
            let label = kind == .deleted ? "Deleted messages" : "Earlier edits"
            rows.append(AstroHistoryViewerEntry(stableId: rows.count, section: section, text: label, isFaded: false))
            for item in items {
                let text = "\(item.chatTitle) · \(dateFormat.string(from: item.capturedAt))\n\(item.text)"
                rows.append(AstroHistoryViewerEntry(stableId: rows.count, section: section, text: text, isFaded: kind == .deleted && fadeDeleted))
            }
        }
        if rows.isEmpty {
            rows.append(AstroHistoryViewerEntry(stableId: 0, section: 0, text: "No eligible message edits or deletions are saved on this device.", isFaded: true))
        }
        let list = ItemListNodeState(presentationData: presentation, entries: rows, style: .blocks)
        return (controller, (list, context))
    }
    return ItemListController(context: context, state: state)
}
