import UIKit
import AccountContext
import AppBundle
import AstroSettings
import AstroSettingsUI
import ChatControllerInteraction
import ContextUI
import Display
import ReactionSelectionNode
import SwiftSignalKit
import TelegramCore
import UndoUI

func astroEligibleFavoriteReactionAnchor(_ message: EngineRawMessage) -> Bool {
    return message.id.namespace == Namespaces.Message.Cloud
        && message.adAttribute == nil && message.activeEphemeralReplacementMessage == nil
        && !message.isCopyProtected() && !message.containsSecretMedia && message.restrictedContentAttribute == nil
        && !message.attributes.contains { $0 is AutoremoveTimeoutMessageAttribute || $0 is AutoclearTimeoutMessageAttribute }
}

func astroFavoriteReactionKey(_ item: ReactionItem, ordinaryBuiltins: Set<String>) -> String? {
    guard !item.isCustom, case let .builtin(key) = item.reaction.rawValue, ordinaryBuiltins.contains(key) else { return nil }
    return key
}

func astroDeviceChatFavoriteReactionMenuItem(context: AccountContext, peerId: EnginePeer.Id, state: AstroDeviceChatFavoriteReactionState, offered: [String], interaction: ChatControllerInteraction) -> ContextMenuItem {
    return .action(ContextMenuActionItem(text: "Favorite Reactions for This Chat", icon: { _ in nil }, action: { controller, _ in
        let update: (AstroDeviceChatFavoriteChange) -> Void = { change in
            astroWithActiveChatAccount(context: context, interaction: interaction) {
                let _ = (astroUpdateDeviceChatFavoriteReactions(account: context.account, peerId: peerId, change: change)
                |> deliverOnMainQueue).startStandalone(next: { result in
                    guard interaction.canReadHistory else { return }
                    switch result {
                    case .saved:
                        astroPlayConfiguredTouchSound(context: context)
                    case .limitReached:
                        interaction.displayUndo(.info(title: nil, text: "Choose up to three favorites for this chat.", timeout: nil, customUndoText: nil))
                    case .unavailable:
                        interaction.displayUndo(.info(title: nil, text: "That favorite is not available in this chat.", timeout: nil, customUndoText: nil))
                    }
                })
            }
        }
        var seen = Set<String>()
        var items: [ContextMenuItem] = offered.filter { seen.insert($0).inserted }.map { key in
            let isSaved = state.preferred.preferred.contains(key)
            return .action(ContextMenuActionItem(text: isSaved ? key + "  Favorite" : key, icon: { theme in
                guard isSaved else { return nil }
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
            }, action: { controller, dismiss in
                let apply = { update(.set(key, enabled: !isSaved)) }
                if let controller {
                    controller.dismiss(completion: apply)
                } else {
                    dismiss(.default)
                    apply()
                }
            }))
        }
        if !state.preferred.preferred.isEmpty {
            items.append(.action(ContextMenuActionItem(text: "Clear Chat Favorites", textColor: .destructive, icon: { _ in nil }, action: { controller, dismiss in
                let apply = { update(.clear) }
                if let controller {
                    controller.dismiss(completion: apply)
                } else {
                    dismiss(.default)
                    apply()
                }
            })))
        }
        items.append(.separator)
        items.append(.action(ContextMenuActionItem(text: "Move up to three existing standard reactions forward on this device. Choosing a favorite here does not send a reaction.", textColor: .disabled, textLayout: .multiline, icon: { _ in nil }, action: nil as ((ContextMenuActionItem.Action) -> Void)?)))
        controller?.pushItems(items: .single(ContextController.Items(content: .list(items))))
    }))
}
