import UIKit
import AccountContext
import AppBundle
import AstroSettings
import ChatControllerInteraction
import ContextUI
import Display
import SwiftSignalKit
import TelegramCore
import UndoUI

func astroDeviceChatTextScaleMenuItem(context: AccountContext, peerId: EnginePeer.Id, current: AstroChatTextScale, interaction: ChatControllerInteraction) -> ContextMenuItem {
    return .action(ContextMenuActionItem(text: "Text Size for This Chat", icon: { _ in nil }, action: { controller, _ in
        let choices: [ContextMenuItem] = AstroChatTextScale.allCases.map { choice in
            let title: String
            switch choice {
            case .inherit: title = "Use App Text Size"
            case .smaller: title = "One Step Smaller"
            case .larger: title = "One Step Larger"
            }
            return .action(ContextMenuActionItem(text: title, icon: { theme in
                guard current == choice else { return nil }
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
            }, action: { controller, dismiss in
                let apply = {
                    guard interaction.canReadHistory else { return }
                    let _ = (astroSetDeviceChatTextScale(account: context.account, peerId: peerId, choice: choice)
                    |> deliverOnMainQueue).startStandalone(next: { done in
                        if !done, interaction.canReadHistory {
                            interaction.displayUndo(.info(title: nil, text: "Text size is not available for this chat.", timeout: nil, customUndoText: nil))
                        }
                    })
                }
                if let controller {
                    controller.dismiss(completion: apply)
                } else {
                    dismiss(.default)
                    apply()
                }
            }))
        }
        let explanation = ContextMenuItem.action(ContextMenuActionItem(text: "Only message text in this chat is adjusted, on this device. Accessibility text sizes take priority.", textColor: .disabled, textLayout: .multiline, icon: { _ in nil }, action: nil))
        controller?.pushItems(items: .single(ContextController.Items(content: .list(choices + [.separator, explanation]))))
    }))
}
