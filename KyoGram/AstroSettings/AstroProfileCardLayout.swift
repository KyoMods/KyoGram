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

    public static func opacity(contentOffset: CGFloat) -> CGFloat {
        guard contentOffset.isFinite else { return 0 }
        return 1 - min(1, max(0, contentOffset - 8) / 54)
    }

    /// Width and side margin belong to the content band. Only its origin is in viewport coordinates.
    public static func placement(width: CGFloat, safeInset: CGFloat, bandMinX: CGFloat = 0, navigationBottom: CGFloat, contentOffset: CGFloat, avatar: CGRect, detailsBottom: CGFloat, availableBottom: CGFloat) -> Placement? {
        guard [bandMinX, width, safeInset, navigationBottom, contentOffset, avatar.minY, avatar.height, detailsBottom, availableBottom].allSatisfy(\.isFinite),
              width > 0, safeInset >= 0, navigationBottom >= 0, avatar.height >= 44 else { return nil }

        let x = max(16, safeInset)
        let cardWidth = width - 2 * x
        // The native portrait straddles the top edge of its identity card.
        // On Dynamic Island this creates a distinct layout without moving
        // the avatar, its tappable view, or the native collapse mask.
        let top = max(navigationBottom + 3, avatar.midY)
        let bottom = min(availableBottom - 4, max(avatar.maxY, detailsBottom) + 10)
        // Do not dim the card at rest if the host starts a few points scrolled.
        let opacity = Self.opacity(contentOffset: contentOffset)
        guard opacity > 0, cardWidth >= 280, bottom - top >= 52 else { return nil }
        return Placement(frame: CGRect(x: bandMinX + x, y: top, width: cardWidth, height: bottom - top), opacity: opacity)
    }
}

#if canImport(UIKit)
import UIKit

/// A decorative material only: the native avatar, labels, buttons and their hit targets stay intact.
public final class AstroProfileIdentityCardView: UIView {
    private let blur = UIVisualEffectView(effect: nil)
    private let wash = CAGradientLayer()
    private var materialStyle: UIBlurEffect.Style?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.accessibilityElementsHidden = true
        self.layer.cornerRadius = 24
        self.layer.cornerCurve = .continuous
        self.clipsToBounds = true
        self.blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.blur.frame = self.bounds
        self.addSubview(self.blur)
        self.wash.startPoint = CGPoint(x: 0, y: 0)
        self.wash.endPoint = CGPoint(x: 1, y: 1)
        self.blur.contentView.layer.addSublayer(self.wash)
    }

    public required init?(coder: NSCoder) { return nil }

    public override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.wash.frame = self.blur.contentView.bounds
        CATransaction.commit()
    }

    public func update(surface: UIColor, accent: UIColor, ink: UIColor, isDark: Bool, hasCoverColor: Bool) {
        let contrast = UIAccessibility.isDarkerSystemColorsEnabled
        let solid = contrast || UIAccessibility.isReduceTransparencyEnabled
        let style: UIBlurEffect.Style? = solid ? nil : (isDark || hasCoverColor ? .systemThinMaterialDark : .systemThinMaterialLight)
        if self.materialStyle != style {
            self.materialStyle = style
            self.blur.effect = style.map { UIBlurEffect(style: $0) }
        }
        let base = hasCoverColor ? UIColor.black : surface
        let edge = hasCoverColor ? UIColor.white : ink
        self.backgroundColor = solid ? base : .clear
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // The tint and hairline remain visible on a flat wallpaper, even with no detail to blur.
        self.wash.colors = [
            (hasCoverColor ? UIColor.black : accent).withAlphaComponent(solid ? 0 : (hasCoverColor ? 0.26 : 0.17)).cgColor,
            base.withAlphaComponent(solid ? 0 : 0.34).cgColor
        ]
        self.layer.borderColor = edge.withAlphaComponent(contrast ? 0.74 : 0.33).cgColor
        self.layer.borderWidth = contrast ? 1.5 : 1
        CATransaction.commit()
    }
}
#endif
