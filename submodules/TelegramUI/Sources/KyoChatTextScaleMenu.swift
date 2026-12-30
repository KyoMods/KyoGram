import UIKit
import AccountContext
import AppBundle
import KyoSettings
import KyoSettingsUI
import ChatControllerInteraction
import ContextUI
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import UndoUI

func kyoWithActiveChatAccount(context: AccountContext, interaction: ChatControllerInteraction, action: @escaping () -> Void) {
    let shared = context.sharedContext
    let accountId = context.account.id
    let _ = (combineLatest(shared.activeAccountContexts, shared.appLockContext.isPasscodeLocked, shared.applicationBindings.applicationIsActive)
    |> take(1)
    |> deliverOnMainQueue).startStandalone(next: { accounts, isLocked, isActive in
        guard isActive, !isLocked, accounts.primary?.account.id == accountId, interaction.canReadHistory else { return }
        action()
    })
}

func kyoDeviceChatTextScaleMenuItem(context: AccountContext, peerId: EnginePeer.Id, current: KyoChatTextScale, interaction: ChatControllerInteraction) -> ContextMenuItem {
    let strings = context.sharedContext.currentPresentationData.with { $0.strings }
    let tr: (String, String, String) -> String = { strings.kyoText($0, $1, $2) }
    return .action(ContextMenuActionItem(text: tr("Chat.TextSize.Title", "Text Size for This Chat", "Размер текста в этом чате"), icon: { theme in
        let config = UIImage.SymbolConfiguration(pointSize: 18.0, weight: .regular)
        return UIImage(systemName: "textformat.size", withConfiguration: config)?.withTintColor(theme.contextMenu.primaryColor, renderingMode: .alwaysOriginal)
    }, action: { controller, _ in
        let choices: [ContextMenuItem] = KyoChatTextScale.allCases.map { choice in
            let title: String
            switch choice {
            case .inherit: title = tr("Chat.TextSize.UseAppSize", "Use App Text Size", "Как в настройках приложения")
            case .smaller: title = tr("Chat.TextSize.Smaller", "One Step Smaller", "На один шаг меньше")
            case .larger: title = tr("Chat.TextSize.Larger", "One Step Larger", "На один шаг больше")
            }
            return .action(ContextMenuActionItem(text: current == choice ? strings.kyoText("Chat.TextSize.Current", "{0} (Current)", "{0} (сейчас)", arguments: [title]) : title, icon: { theme in
                guard current == choice else { return nil }
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
            }, action: { controller, dismiss in
                let apply = {
                    kyoWithActiveChatAccount(context: context, interaction: interaction) {
                        let _ = (kyoSetDeviceChatTextScale(account: context.account, peerId: peerId, choice: choice)
                        |> deliverOnMainQueue).startStandalone(next: { done in
                            if done {
                                kyoPlayConfiguredTouchSound(context: context)
                            } else if interaction.canReadHistory {
                                interaction.displayUndo(.info(title: nil, text: tr("Chat.TextSize.Unavailable", "Text size is not available for this chat.", "В этом чате нельзя изменить размер текста."), timeout: nil, customUndoText: nil))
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
        let explanation = ContextMenuItem.action(ContextMenuActionItem(text: tr("Chat.TextSize.Explanation", "Only message text in this chat is adjusted, on this device. Accessibility text sizes take priority.", "Меняется только размер текста сообщений в этом чате на этом устройстве. Настройки универсального доступа имеют приоритет."), textColor: .disabled, textLayout: .multiline, icon: { _ in nil }, action: nil as ((ContextMenuActionItem.Action) -> Void)?))
        controller?.pushItems(items: .single(ContextController.Items(content: .list(choices + [.separator, explanation]))))
    }))
}
