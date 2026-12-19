import UIKit
import AccountContext
import AppBundle
import AstroSettings
import AstroSettingsUI
import ChatControllerInteraction
import ContextUI
import Display
import SwiftSignalKit
import TelegramCore
import UndoUI

func astroWithActiveChatAccount(context: AccountContext, interaction: ChatControllerInteraction, action: @escaping () -> Void) {
    let shared = context.sharedContext
    let accountId = context.account.id
    let _ = (combineLatest(shared.activeAccountContexts, shared.appLockContext.isPasscodeLocked, shared.applicationBindings.applicationIsActive)
    |> take(1)
    |> deliverOnMainQueue).startStandalone(next: { accounts, isLocked, isActive in
        guard isActive, !isLocked, accounts.primary?.account.id == accountId, interaction.canReadHistory else { return }
        action()
    })
}

func astroDeviceChatTextScaleMenuItem(context: AccountContext, peerId: EnginePeer.Id, current: AstroChatTextScale, interaction: ChatControllerInteraction) -> ContextMenuItem {
    return .action(ContextMenuActionItem(text: "Text Size for This Chat", icon: { _ in nil }, action: { controller, _ in
        let choices: [ContextMenuItem] = AstroChatTextScale.allCases.map { choice in
            let title: String
            switch choice {
            case .inherit: title = "Use App Text Size"
            case .smaller: title = "One Step Smaller"
            case .larger: title = "One Step Larger"
            }
            return .action(ContextMenuActionItem(text: current == choice ? title + " (Current)" : title, icon: { theme in
                guard current == choice else { return nil }
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
            }, action: { controller, dismiss in
                let apply = {
                    astroWithActiveChatAccount(context: context, interaction: interaction) {
                        let _ = (astroSetDeviceChatTextScale(account: context.account, peerId: peerId, choice: choice)
                        |> deliverOnMainQueue).startStandalone(next: { done in
                            if done {
                                astroPlayConfiguredTouchSound(context: context)
                            } else if interaction.canReadHistory {
                                interaction.displayUndo(.info(title: nil, text: "Text size is not available for this chat.", timeout: nil, customUndoText: nil))
                            }
                        })
                    }
                }
                if let controller {
                    controller.dismiss(completion: apply)
                } else {
                    dismiss(.default)
                    apply()
                }
            }))
        }
        let explanation = ContextMenuItem.action(ContextMenuActionItem(text: "Only message text in this chat is adjusted, on this device. Accessibility text sizes take priority.", textColor: .disabled, textLayout: .multiline, icon: { _ in nil }, action: nil as ((ContextMenuActionItem.Action) -> Void)?))
        controller?.pushItems(items: .single(ContextController.Items(content: .list(choices + [.separator, explanation]))))
    }))
}
