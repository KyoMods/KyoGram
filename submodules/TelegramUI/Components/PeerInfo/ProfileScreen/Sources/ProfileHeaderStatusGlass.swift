import UIKit
import AstroSettings
import ComponentFlow
import Display
import GlassBackgroundComponent
import TelegramCore
import TelegramPresentationData

/// A non-interactive backing of the existing emoji component. A child shares the real mark's
/// transitions and clipping without adding another name follower or taking over its gestures.
@MainActor
final class ProfileHeaderStatusGlass {
    private weak var host: UIView?
    private var appearance: (account: Int64, decoration: AstroProfileDecoration, theme: PresentationTheme)?
    private var observer: AstroProfileDecorationAccessibilityObserver?
    private var backing: GlassBackgroundView?

    func update(shown: (Int64, UIView)?, peerStatus: PeerEmojiStatus?, accountRecordId: Int64, theme: PresentationTheme) {
        let fileId: Int64?
        let isCollectible: Bool
        switch peerStatus?.content {
        case let .emoji(id)?:
            (fileId, isCollectible) = (id, false)
        case let .starGift(_, id, _, _, _, _, _, _, _)?:
            (fileId, isCollectible) = (id, true)
        case nil:
            (fileId, isCollectible) = (nil, false)
        }
        if let (shownFileId, host) = shown,
           let decoration = AstroProfilePreferences.decorationForDisplayedEmojiStatus(displayedFileId: shownFileId, peerStatusFileId: fileId, isCollectible: isCollectible) {
            self.host = host
            self.appearance = (accountRecordId, decoration, theme)
            if self.observer == nil {
                self.observer = AstroProfileDecorationAccessibilityObserver { [weak self] in self?.refresh() }
            }
        } else {
            self.host = nil
            self.appearance = nil
            self.observer = nil
        }
        self.refresh()
    }

    private func refresh() {
        guard let host = self.host, !host.isHidden, !host.bounds.isEmpty, let appearance = self.appearance,
              AstroProfilePreferences().usesDecoration(appearance.decoration, accountRecordId: appearance.account, hasExistingContent: true, reduceTransparency: UIAccessibility.isReduceTransparencyEnabled, increaseContrast: UIAccessibility.isDarkerSystemColorsEnabled) else {
            self.backing?.removeFromSuperview()
            self.backing = nil
            return
        }
        let backing = self.backing ?? GlassBackgroundView()
        self.backing = backing
        if backing.superview !== host {
            backing.isUserInteractionEnabled = false
            backing.isAccessibilityElement = false
            backing.accessibilityElementsHidden = true
            // EmojiStatusComponent draws its glyph directly into CALayers as well as subviews.
            // Keep both kinds of content above the backing, including after animation-layer reuse.
            backing.layer.zPosition = -1.0
            host.insertSubview(backing, at: 0)
        }
        let theme = appearance.theme
        backing.frame = host.bounds.insetBy(dx: -1.5, dy: -1.5)
        let radius = backing.bounds.height * 0.5
        backing.layer.cornerRadius = radius
        backing.layer.borderWidth = UIScreenPixel
        backing.layer.borderColor = theme.list.itemPrimaryTextColor.withAlphaComponent(0.35).cgColor
        backing.update(size: backing.bounds.size, cornerRadius: radius, isDark: theme.overallDarkAppearance, tintColor: .init(kind: .panel, innerColor: theme.list.itemAccentColor.withAlphaComponent(0.16)), transition: .immediate)
    }
}
