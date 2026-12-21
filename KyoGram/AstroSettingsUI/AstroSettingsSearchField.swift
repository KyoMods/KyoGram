import UIKit

final class AstroSettingsSearchField: UITextField {
    let caption = UILabel()
    let loupe = UIImageView()
    var reduceMotion: () -> Bool = { false }
    struct SearchInk {
        let listBackground: UIColor
        let fallbackBackground: UIColor
        let primary: UIColor
        let query: UIColor
        let caption: UIColor
        let icon: UIColor
    }
    var ink: SearchInk?

    private static let positionKey = "kyogram.search.position"
    private static let opacityKey = "kyogram.search.opacity"

    private struct AccessoryGeometry: Equatable {
        let bounds: CGRect
        let icon: CGFloat
        let labelWidth: CGFloat
        let mirrored: Bool
    }

    private var lastGeometry: AccessoryGeometry?
    private var lastIdle: Bool?
    private var lastFocused: Bool?

    override init(frame: CGRect) {
        super.init(frame: frame)
        textAlignment = .center
        borderStyle = .none
        autocapitalizationType = .none
        autocorrectionType = .no
        returnKeyType = .search
        clearButtonMode = .whileEditing
        accessibilityTraits.insert(.searchField)
        clipsToBounds = true
        loupe.contentMode = .scaleAspectFit
        loupe.isAccessibilityElement = false
        caption.isAccessibilityElement = false
        caption.textAlignment = .center
        caption.lineBreakMode = .byTruncatingTail
        for accessory in [loupe as UIView, caption] {
            accessory.isUserInteractionEnabled = false
            addSubview(accessory)
        }
        addTarget(self, action: #selector(refreshLayout), for: [.editingDidBegin, .editingDidEnd, .editingChanged])
    }

    required init?(coder: NSCoder) { return nil }

    @objc private func refreshLayout() { setNeedsLayout() }

    // Equal insets keep the typed query centered even with the native clear button.
    override func textRect(forBounds bounds: CGRect) -> CGRect {
        bounds.insetBy(dx: min(36, bounds.width / 3), dy: 0)
    }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { textRect(forBounds: bounds) }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // The first list layout can run before the actual backdrops are attached.
        setNeedsLayout()
    }

    private func updateInk() {
        guard let ink, let fill = backgroundColor else { return }
        func paint(_ color: UIColor) -> AstroSettingsLandingVisuals.Paint {
            let color = color.resolvedColor(with: traitCollection)
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
            var alpha = color.cgColor.alpha
            if !color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
                if color.getWhite(&red, alpha: &alpha) {
                    green = red
                    blue = red
                }
            }
            func byte(_ value: CGFloat) -> UInt32 {
                value.isFinite ? UInt32((min(1.0, max(0.0, value)) * 255).rounded()) : 0
            }
            return .init(rgb: (byte(red) << 16) | (byte(green) << 8) | byte(blue), alpha: Double(alpha))
        }
        // Root grouped fills are shared by the ItemList and ListView. Inspect the
        // layers actually intervening under this row, including translucent variants.
        var layers: [AstroSettingsLandingVisuals.Paint] = []
        var ancestor = superview
        var reachedOpaqueLayer = false
        while let view = ancestor {
            if let color = view.backgroundColor {
                let paper = paint(color)
                if paper.alpha > 0 { layers.append(paper) }
                if paper.alpha >= 1.0 {
                    reachedOpaqueLayer = true
                    break
                }
            }
            ancestor = view.superview
        }
        if !reachedOpaqueLayer && window == nil { layers.append(paint(ink.listBackground)) }

        let surface = AstroSettingsLandingVisuals.compositeRGB(
            background: paint(ink.fallbackBackground).rgb, layers: Array(layers.reversed()) + [paint(fill)]
        )
        let primary = paint(ink.primary).rgb
        func readable(_ preferred: UIColor, text: Bool) -> UIColor {
            guard let fallback = AstroSettingsLandingVisuals.searchInkFallback(paint(preferred), surface: surface, primary: primary, text: text) else {
                return preferred
            }
            return UIColor(red: CGFloat((fallback >> 16) & 255) / 255,
                           green: CGFloat((fallback >> 8) & 255) / 255,
                           blue: CGFloat(fallback & 255) / 255, alpha: 1)
        }
        let queryColor = readable(ink.query, text: true)
        let captionColor = readable(ink.caption, text: true)
        let iconColor = readable(ink.icon, text: false)
        if textColor != queryColor { textColor = queryColor }
        if caption.textColor != captionColor { caption.textColor = captionColor }
        if loupe.tintColor != iconColor { loupe.tintColor = iconColor }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        updateInk()
        layer.cornerRadius = bounds.height / 2
        let focused = isFirstResponder
        let idle = !focused && (text ?? "").isEmpty
        let icon = min(21, max(16, font?.pointSize ?? 17), bounds.width)
        let gap: CGFloat = 6
        let labelWidth = min(ceil(caption.intrinsicContentSize.width), max(0, bounds.width - 32 - icon - gap))
        let centeredX = floor((bounds.width - labelWidth - gap - icon) / 2)
        let mirrored = effectiveUserInterfaceLayoutDirection == .rightToLeft
        let geometry = AccessoryGeometry(bounds: bounds, icon: icon, labelWidth: labelWidth, mirrored: mirrored)
        let geometryChanged = geometry != lastGeometry
        let focusChanged = lastFocused.map { $0 != focused } ?? false
        let interrupted = loupe.layer.animation(forKey: Self.positionKey) != nil
        let shouldMove = window != nil && !UIAccessibility.isReduceMotionEnabled && !reduceMotion()
        if !shouldMove {
            loupe.layer.removeAnimation(forKey: Self.positionKey)
            caption.layer.removeAnimation(forKey: Self.positionKey)
            caption.layer.removeAnimation(forKey: Self.opacityKey)
        }
        let animateFocus = AstroSettingsLandingVisuals.animateSearch(canMove: shouldMove, focusChanged: focusChanged, idleChanged: lastIdle != idle, inFlight: interrupted, geometryChanged: geometryChanged)
        lastFocused = focused
        guard lastIdle != idle || geometryChanged else { return }
        lastGeometry = geometry
        lastIdle = idle

        let centeredIconX = mirrored ? centeredX + labelWidth + gap : centeredX
        let leadingInset = min(12, max(0, bounds.width - icon))
        let activeIconX = mirrored ? bounds.width - leadingInset - icon : leadingInset
        let iconX = idle ? centeredIconX : activeIconX
        let labelX = mirrored ? iconX - gap - labelWidth : iconX + icon + gap
        let iconFrame = CGRect(x: iconX, y: (bounds.height - icon) / 2, width: icon, height: icon)
        let labelFrame = CGRect(x: labelX, y: 0, width: labelWidth, height: bounds.height)
        // A keyboard or ListView layout pass can coincide with focus, and
        // UIKit can lay the row out with implicit UIView animations disabled.
        // Set the final model geometry once, then animate just our own layers.
        let oldIcon = loupe.layer.presentation()?.position ?? loupe.layer.position
        let oldLabel = caption.layer.presentation()?.position ?? caption.layer.position
        let oldAlpha = caption.layer.presentation()?.opacity ?? caption.layer.opacity
        UIView.performWithoutAnimation {
            self.loupe.frame = iconFrame
            self.caption.frame = labelFrame
            self.caption.alpha = idle ? 1 : 0
        }
        guard animateFocus else { return }
        func animate(_ layer: CALayer, key: String, path: String, from: Any, to: Any) {
            let motion = CABasicAnimation(keyPath: path)
            motion.fromValue = from
            motion.toValue = to
            motion.duration = 0.22
            motion.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(motion, forKey: key)
        }
        animate(loupe.layer, key: Self.positionKey, path: "position", from: NSValue(cgPoint: oldIcon), to: NSValue(cgPoint: loupe.layer.position))
        animate(caption.layer, key: Self.positionKey, path: "position", from: NSValue(cgPoint: oldLabel), to: NSValue(cgPoint: caption.layer.position))
        animate(caption.layer, key: Self.opacityKey, path: "opacity", from: oldAlpha, to: caption.layer.opacity)
    }
}
