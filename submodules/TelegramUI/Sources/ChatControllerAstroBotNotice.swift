import UIKit
import AccountContext
import ChatInterfaceState
import AstroSettings
import Display
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore

extension ChatControllerImpl {
    func astroShowBotSafetyNoticeIfNeeded() {
        guard case .standard(.default) = self.presentationInterfaceState.mode,
              case let .peer(peerId) = self.chatLocation else { return }
        let accountId = self.context.account.peerId.toInt64()
        let preferences = AstroBotNoticePreferences.shared
        guard preferences.isEnabled(accountId: accountId) else { return }

        let _ = (self.context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: peerId))
        |> deliverOnMainQueue).startStandalone(next: { [weak self] peer in
            guard let self, self.view.window != nil,
                  self.effectiveNavigationController?.topViewController === self,
                  case let .user(user) = peer, user.botInfo != nil,
                  preferences.markShownIfNeeded(accountId: accountId, botId: peerId.toInt64()) else { return }

            self.present(textAlertController(
                context: self.context,
                title: "Bot Chat",
                text: "The bot operator may receive what you send in this chat. Keep passwords and verification codes private.",
                actions: [TextAlertAction(type: .defaultAction, title: self.presentationInterfaceState.strings.Common_OK, action: {})]
            ), in: .window(.root))
        })
    }
}
