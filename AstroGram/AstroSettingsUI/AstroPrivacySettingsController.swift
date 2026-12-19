import Foundation
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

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
        if self.stableId == 0 {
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
        default:
            break
        }
    }
    let state = combineLatest(context.sharedContext.presentationData, change)
    |> deliverOnMainQueue
    |> map { presentationData, _ -> (ItemListControllerState, (ItemListNodeState, (Int, Bool) -> Void)) in
        let data = ItemListPresentationData(presentationData)
        let controller = ItemListControllerState(presentationData: data, title: .text("Activity Privacy"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let ghost = privacy.ghostMode
        let entries = [
            AstroPrivacyEntry(stableId: 0, title: "These settings apply to this account on this app. They change only optional indicators, not delivery. A previously shared indicator may take a moment to disappear.", value: false, enabled: false),
            AstroPrivacyEntry(stableId: 1, title: "Ghost Mode: Hide Activity Indicators", value: ghost, enabled: true),
            AstroPrivacyEntry(stableId: 2, title: "Hide Typing Indicator", value: ghost || privacy.suppressTyping, enabled: !ghost),
            AstroPrivacyEntry(stableId: 3, title: "Hide Recording Indicator", value: ghost || privacy.suppressRecording, enabled: !ghost),
            AstroPrivacyEntry(stableId: 4, title: "Hide Upload Indicator", value: ghost || privacy.suppressUploading, enabled: !ghost)
        ]
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), update))
    }
    return ItemListController(context: context, state: state)
}
