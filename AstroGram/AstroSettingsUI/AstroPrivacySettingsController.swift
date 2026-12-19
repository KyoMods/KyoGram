import Foundation
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramUIPreferences

private struct AstroPrivacyEntry: ItemListNodeEntry {
    let stableId: Int
    let title: String
    let value: Bool
    let enabled: Bool

    var section: ItemListSectionId { return 0 }

    static func < (lhs: Self, rhs: Self) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        if self.stableId == 0 || self.stableId == 7 || self.stableId == 10 || self.stableId == 14 {
            return ItemListTextItem(presentationData: presentationData, text: .plain(self.title), sectionId: self.section)
        }
        let update = arguments as! (Int, Bool) -> Void
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: self.title, value: self.value, enabled: self.enabled, sectionId: self.section, style: .blocks, updated: { update(self.stableId, $0) })
    }
}

func astroPrivacySettingsController(context: AccountContext) -> ViewController {
    let accountId = context.account.peerId.toInt64()
    let privacy = AstroPrivacySettings(accountId: accountId)
    let change: Signal<Bool, NoError> = Signal { subscriber in
        let observation = NotificationCenter.default.addObserver(forName: AstroPrivacySettings.publicationDidChange, object: nil, queue: nil) { notification in
            if (notification.object as? NSNumber)?.int64Value == accountId {
                subscriber.putNext(true)
            }
        }
        subscriber.putNext(true)
        return ActionDisposable {
            NotificationCenter.default.removeObserver(observation)
        }
    }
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
            let _ = updateAstroNotificationDisplaySettings(engine: context.engine, hideRecipientAccount: value).startStandalone()
        case 13:
            privacy.markPrivateChatReadAfterReply = value
        case 15:
            privacy.requireWebWarnings = value
        default:
            break
        }
    }
    let state = combineLatest(context.sharedContext.presentationData, change, astroNotificationDisplaySettings(engine: context.engine))
    |> deliverOnMainQueue
    |> map { presentationData, _, hideRecipientAccount -> (ItemListControllerState, (ItemListNodeState, (Int, Bool) -> Void)) in
        let data = ItemListPresentationData(presentationData)
        let controller = ItemListControllerState(presentationData: data, title: .text("Activity Privacy"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let ghost = privacy.ghostMode
        let entries = [
            AstroPrivacyEntry(stableId: 0, title: "These settings apply to this account on this app. They do not change message delivery. To exempt a private chat from Ghost Mode, use its chat-list menu. Individual switches still apply. A previously shared indicator may take a moment to disappear.", value: false, enabled: false),
            AstroPrivacyEntry(stableId: 1, title: "Ghost Mode", value: ghost, enabled: true),
            AstroPrivacyEntry(stableId: 2, title: "Hide Typing Indicator", value: ghost || privacy.suppressTyping, enabled: !ghost),
            AstroPrivacyEntry(stableId: 3, title: "Hide Recording Indicator", value: ghost || privacy.suppressRecording, enabled: !ghost),
            AstroPrivacyEntry(stableId: 4, title: "Hide Upload Indicator", value: ghost || privacy.suppressUploading, enabled: !ghost),
            AstroPrivacyEntry(stableId: 5, title: "Keep Private Chats Unread by Default", value: !privacy.automaticallyReadsPrivateChats, enabled: !ghost),
            AstroPrivacyEntry(stableId: 6, title: "Confirm “Mark Read Through Here”", value: privacy.confirmManualRead, enabled: true),
            AstroPrivacyEntry(stableId: 7, title: "Use Mark Read Through Here in a private message’s menu to send a read receipt. This does not change secret chats, groups, chat-list swipe actions, or reads on other devices.", value: false, enabled: false),
            AstroPrivacyEntry(stableId: 8, title: "Send Without Sound in Ghost Mode", value: privacy.silentSend == .ghostOnly, enabled: true),
            AstroPrivacyEntry(stableId: 9, title: "Always Send Without Sound", value: privacy.silentSend == .always, enabled: true),
            AstroPrivacyEntry(stableId: 10, title: "Sending without sound uses Telegram’s muted delivery in supported chats. Scheduling remains available from Telegram’s existing Send menu when the chat supports it.", value: false, enabled: false),
            AstroPrivacyEntry(stableId: 11, title: "Hide My Number in Settings", value: privacy.hidePhoneInSettings, enabled: true),
            AstroPrivacyEntry(stableId: 12, title: "Hide Account Name in New Notifications", value: hideRecipientAccount, enabled: true),
            AstroPrivacyEntry(stableId: 13, title: "Mark Private Chats Read After Replying", value: privacy.markPrivateChatReadAfterReply, enabled: true),
            AstroPrivacyEntry(stableId: 14, title: "Once Telegram delivers an ordinary reply, send a read receipt through the message you replied to. Scheduled replies and secret chats are unchanged.", value: false, enabled: false),
            AstroPrivacyEntry(stableId: 15, title: "Warn Before HTTP Links and Mini Apps", value: privacy.requireWebWarnings, enabled: true)
        ]
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), update))
    }
    return ItemListController(context: context, state: state)
}
