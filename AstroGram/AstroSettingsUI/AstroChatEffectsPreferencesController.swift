import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroChatEffectEntry: ItemListNodeEntry {
    let effect: AstroChatEffect
    let enabled: Bool
    var section: ItemListSectionId { return 0 }

    var stableId: Int {
        switch self.effect {
        case .bubbleGlow: return 0
        case .hideDeleteParticles: return 1
        case .sendLandingPulse: return 2
        case .risingMessageText: return 3
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let update = arguments as! (AstroChatEffect, Bool) -> Void
        let title: String
        let description: String
        switch self.effect {
        case .bubbleGlow:
            title = "Message Bubble Glow"
            description = "Adds a subtle theme-colored halo outside chat bubbles. Reopen the chat to refresh the appearance."
        case .hideDeleteParticles:
            title = "Turn Off Deletion Particles"
            description = "Keeps the usual list transition instead of the dust effect when a message is removed."
        case .sendLandingPulse:
            title = "Text Send Landing Pulse"
            description = "Adds a tiny bounce at the end of the animation when you send text from the composer."
        case .risingMessageText:
            title = "Slide In New Message Text"
            description = "Gently slides the text into its bubble when new messages are animated into the list."
        }
        let effect = self.effect
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, text: description, value: self.enabled, sectionId: self.section, style: .blocks, updated: { update(effect, $0) })
    }
}

func astroChatEffectsPreferencesController(context: AccountContext) -> ViewController {
    let accountId = context.account.id.int64
    let preferences = AstroChatEffectsPreferences.shared
    let read = { AstroChatEffect.allCases.map { AstroChatEffectEntry(effect: $0, enabled: preferences.isEnabled($0, accountId: accountId)) } }
    let entries = ValuePromise(read(), ignoreRepeated: true)
    let update: (AstroChatEffect, Bool) -> Void = { effect, enabled in
        preferences.setEnabled(effect, enabled: enabled, accountId: accountId)
        entries.set(read())
    }
    let state = combineLatest(context.sharedContext.presentationData, entries.get())
    |> map { presentation, entries -> (ItemListControllerState, (ItemListNodeState, (AstroChatEffect, Bool) -> Void)) in
        let data = ItemListPresentationData(presentation)
        return (ItemListControllerState(presentationData: data, title: .text("Chat Effects"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), update))
    }
    return ItemListController(context: context, state: state)
}
