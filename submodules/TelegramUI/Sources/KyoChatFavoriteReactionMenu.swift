import UIKit
import AccountContext
import AppBundle
import KyoSettings
import KyoSettingsUI
import ChatControllerInteraction
import ContextUI
import Display
import ReactionSelectionNode
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import UndoUI

func kyoEligibleFavoriteReactionAnchor(_ message: EngineRawMessage) -> Bool {
    return message.id.namespace == Namespaces.Message.Cloud
        && message.adAttribute == nil && message.activeEphemeralReplacementMessage == nil
        && !message.isCopyProtected() && !message.containsSecretMedia && message.restrictedContentAttribute == nil
        && !message.attributes.contains { $0 is AutoremoveTimeoutMessageAttribute || $0 is AutoclearTimeoutMessageAttribute }
}

func kyoFavoriteReactionKey(_ item: ReactionItem, ordinaryBuiltins: Set<String>) -> String? {
    guard !item.isCustom, case let .builtin(key) = item.reaction.rawValue, ordinaryBuiltins.contains(key) else { return nil }
    return key
}

func kyoDeviceChatFavoriteReactionMenuItem(context: AccountContext, peerId: EnginePeer.Id, state: KyoDeviceChatFavoriteReactionState, offered: [String], interaction: ChatControllerInteraction) -> ContextMenuItem {
    let strings = context.sharedContext.currentPresentationData.with { $0.strings }
    let tr: (String, String, String) -> String = { strings.kyoText($0, $1, $2) }
    return .action(ContextMenuActionItem(text: tr("Chat.FavoriteReactions.Title", "Favorite Reactions for This Chat", "Избранные реакции для этого чата"), icon: { theme in
        return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Fave"), color: theme.contextMenu.primaryColor)
    }, action: { controller, _ in
        let update: (KyoDeviceChatFavoriteChange) -> Void = { change in
            kyoWithActiveChatAccount(context: context, interaction: interaction) {
                let _ = (kyoUpdateDeviceChatFavoriteReactions(account: context.account, peerId: peerId, change: change)
                |> deliverOnMainQueue).startStandalone(next: { result in
                    guard interaction.canReadHistory else { return }
                    switch result {
                    case .saved:
                        kyoPlayConfiguredTouchSound(context: context)
                    case .limitReached:
                        interaction.displayUndo(.info(title: nil, text: tr("Chat.FavoriteReactions.Limit", "Choose up to three favorites for this chat.", "Можно выбрать до трёх избранных реакций для этого чата."), timeout: nil, customUndoText: nil))
                    case .unavailable:
                        interaction.displayUndo(.info(title: nil, text: tr("Chat.FavoriteReactions.Unavailable", "That favorite is not available in this chat.", "Эта реакция недоступна в чате."), timeout: nil, customUndoText: nil))
                    }
                })
            }
        }
        var seen = Set<String>()
        var items: [ContextMenuItem] = offered.filter { seen.insert($0).inserted }.map { key in
            let isSaved = state.preferred.preferred.contains(key)
            return .action(ContextMenuActionItem(text: isSaved ? strings.kyoText("Chat.FavoriteReactions.Selected", "{0}  Favorite", "{0}  В избранном", arguments: [key]) : key, icon: { theme in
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
            items.append(.action(ContextMenuActionItem(text: tr("Chat.FavoriteReactions.Clear", "Clear Chat Favorites", "Очистить избранные реакции чата"), textColor: .destructive, icon: { theme in
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Delete"), color: theme.contextMenu.destructiveColor)
            }, action: { controller, dismiss in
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
        items.append(.action(ContextMenuActionItem(text: tr("Chat.FavoriteReactions.Explanation", "Move up to three existing standard reactions forward on this device. Choosing a favorite here does not send a reaction.", "На этом устройстве до трёх обычных реакций можно поставить первыми в списке. При выборе избранной реакции она не отправляется."), textColor: .disabled, textLayout: .multiline, icon: { _ in nil }, action: nil as ((ContextMenuActionItem.Action) -> Void)?)))
        controller?.pushItems(items: .single(ContextController.Items(content: .list(items))))
    }))
}
