import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroChatEffectsArguments {
    let setEffect: (AstroChatEffect, Bool) -> Void
    let setGlass: (AstroInlineButtonGlass) -> Void
}

private enum AstroChatEffectEntry: ItemListNodeEntry {
    case effect(AstroChatEffect, Bool)
    case glassHeader
    case glass(AstroInlineButtonGlass, Bool)

    var section: ItemListSectionId {
        if case .effect = self { return 0 }
        return 1
    }

    var stableId: Int {
        switch self {
        case .effect(.bubbleGlow, _): return 0
        case .effect(.hideDeleteParticles, _): return 1
        case .effect(.sendLandingPulse, _): return 2
        case .effect(.risingMessageText, _): return 3
        case .effect(.typingWave, _): return 4
        case .effect(.authorMiniAvatar, _): return 5
        case .effect(.wallpaperGlow, _): return 6
        case .effect(.winterWallpaper, _): return 7
        case .effect(.messageGlassTint, _): return 8
        case .glassHeader: return 9
        case .glass(.stock, _): return 10
        case .glass(.system, _): return 11
        case .glass(.tinted, _): return 12
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let args = arguments as! AstroChatEffectsArguments
        switch self {
        case .glassHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "INLINE MESSAGE BUTTONS", sectionId: self.section)
        case let .glass(style, selected):
            let title: String
            switch style {
            case .stock: title = "Default Buttons"
            case .system: title = "System Glass Where Available"
            case .tinted: title = "Accent Tint and Blur"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { args.setGlass(style) })
        case let .effect(effect, enabled):
            return self.effectItem(presentationData: presentationData, effect: effect, enabled: enabled, update: args.setEffect)
        }
    }

    private func effectItem(presentationData: ItemListPresentationData, effect: AstroChatEffect, enabled: Bool, update: @escaping (AstroChatEffect, Bool) -> Void) -> ListViewItem {
        let title: String
        let description: String
        switch effect {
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
        case .typingWave:
            title = "Wave Typing Indicator"
            description = "Changes the three dots in the chat title to a wave when someone is typing."
        case .authorMiniAvatar:
            title = "Mini Avatars by Group Sender Names"
            description = "Shows a small avatar alongside an existing sender name on incoming group messages. It doesn't show an avatar for anonymous or forwarded senders."
        case .wallpaperGlow:
            title = "Animate Wallpaper Glow"
            description = "Adds a slow glow behind messages on solid or gradient wallpapers. Pauses when the chat isn't active or accessibility or power settings ask for fewer effects."
        case .winterWallpaper:
            title = "Winter Snow and String Lights"
            description = "Adds subtle snow and a string of lights behind messages on solid or gradient wallpapers. Only runs in the active chat and follows accessibility and power settings."
        case .messageGlassTint:
            title = "Tint Translucent Text Bubbles"
            description = "Adds a hint of your theme accent to existing wallpaper-backed text bubbles. Flat bubbles and content stay unchanged; this does not add extra blur."
        }
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, text: description, value: enabled, sectionId: self.section, style: .blocks, updated: { update(effect, $0) })
    }
}

func astroChatEffectsPreferencesController(context: AccountContext) -> ViewController {
    let accountId = context.account.id.int64
    let preferences = AstroChatEffectsPreferences.shared
    let read = { () -> [AstroChatEffectEntry] in
        let effects = AstroChatEffect.allCases.map { AstroChatEffectEntry.effect($0, preferences.isEnabled($0, accountId: accountId)) }
        let current = preferences.inlineButtonGlass(accountId: accountId)
        return effects + [.glassHeader] + AstroInlineButtonGlass.allCases.map { .glass($0, current == $0) }
    }
    let entries = ValuePromise(read(), ignoreRepeated: true)
    let args = AstroChatEffectsArguments(setEffect: { effect, enabled in
        preferences.setEnabled(effect, enabled: enabled, accountId: accountId)
        entries.set(read())
    }, setGlass: { style in
        preferences.setInlineButtonGlass(style, accountId: accountId)
        entries.set(read())
    })
    let state = combineLatest(context.sharedContext.presentationData, entries.get())
    |> map { presentation, entries -> (ItemListControllerState, (ItemListNodeState, AstroChatEffectsArguments)) in
        let data = ItemListPresentationData(presentation)
        return (ItemListControllerState(presentationData: data, title: .text("Chat Effects"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), args))
    }
    return ItemListController(context: context, state: state)
}
