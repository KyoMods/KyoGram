import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Geometry only. Callers keep native privacy checks, actions, text and photos.
public struct AstroProfileCardLayout {
    public struct Placement: Equatable {
        public let frame: CGRect
        public let opacity: CGFloat
    }

    public struct Spacing: Equatable {
        public let avatarTop: CGFloat
        public let title: CGFloat
        public var headerGrowth: CGFloat { self.avatarTop + self.title }
    }

    /// The stock Dynamic Island Lottie mask is fixed in world coordinates and
    /// shares its collapse progress with the native avatar and title layout.
    /// Keep all three native geometry inputs identical on those devices.
    public static func spacing(cardEnabled: Bool, hasDynamicIsland: Bool) -> Spacing {
        guard cardEnabled, !hasDynamicIsland else { return Spacing(avatarTop: 0, title: 0) }
        return Spacing(avatarTop: 34, title: 4)
    }

    public static func supportsGeometry(width: CGFloat, height: CGFloat, safeInset: CGFloat) -> Bool {
        guard width.isFinite, height.isFinite, safeInset.isFinite, safeInset >= 0 else { return false }
        // PeerInfo passes the section margin (16 on portrait iPhone), not an
        // extra system safe-area inset. Match the width of the profile rows.
        return height >= 510.0 && height >= width && width >= 320.0
            && width - 2 * max(16, safeInset) >= 280
    }

    public static func placement(width: CGFloat, safeInset: CGFloat, navigationBottom: CGFloat, contentOffset: CGFloat, avatar: CGRect, detailsBottom: CGFloat, availableBottom: CGFloat) -> Placement? {
        guard [width, safeInset, navigationBottom, contentOffset, avatar.minY, avatar.height, detailsBottom, availableBottom].allSatisfy(\.isFinite),
              width > 0, safeInset >= 0, navigationBottom >= 0, avatar.height >= 44 else { return nil }

        let x = max(16, safeInset)
        let cardWidth = width - 2 * x
        // The native portrait straddles the top edge of its identity card.
        // On Dynamic Island this creates a distinct layout without moving
        // the avatar, its tappable view, or the native collapse mask.
        let top = max(navigationBottom + 3, avatar.midY)
        let bottom = min(availableBottom - 4, max(avatar.maxY, detailsBottom) + 10)
        // Do not dim the card at rest if the host starts a few points scrolled.
        let opacity = 1 - min(1, max(0, contentOffset - 8) / 54)
        guard opacity > 0, cardWidth >= 280, bottom - top >= 52 else { return nil }
        return Placement(frame: CGRect(x: x, y: top, width: cardWidth, height: bottom - top), opacity: opacity)
    }
}
