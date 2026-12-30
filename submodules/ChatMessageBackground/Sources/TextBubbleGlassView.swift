import UIKit

/// A non-interactive material behind native message content. Unlike masking a generic
/// enclosing view, masking UIVisualEffectView itself lets UIKit mask its backdrop, too.
final class TextBubbleGlassView: UIVisualEffectView {
    private let shapeView = UIImageView()
    private let sheen = CAGradientLayer()
    private var isDarkMaterial: Bool?
    private var usesReducedTransparency: Bool?

    override init(effect: UIVisualEffect?) {
        super.init(effect: effect)
        self.isUserInteractionEnabled = false
        self.isAccessibilityElement = false
        self.accessibilityElementsHidden = true
        self.sheen.colors = [UIColor.white.withAlphaComponent(0.16).cgColor, UIColor.clear.cgColor]
        self.sheen.startPoint = CGPoint(x: 0.1, y: 0.0)
        self.sheen.endPoint = CGPoint(x: 0.8, y: 1.0)
        self.contentView.layer.addSublayer(self.sheen)
    }

    required init?(coder: NSCoder) { return nil }

    private static func linearized(_ value: CGFloat) -> CGFloat {
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    func update(shape: UIImage, fill: UIColor, text: UIColor, fallbackDark: Bool) {
        let resolvedText = text.resolvedColor(with: self.traitCollection)
        let resolvedFill = fill.resolvedColor(with: self.traitCollection)
        // An outgoing bubble can have white text even in a light presentation.
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        let dark: Bool
        if resolvedText.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            let luminance = 0.2126 * Self.linearized(red) + 0.7152 * Self.linearized(green) + 0.0722 * Self.linearized(blue)
            dark = luminance > 0.25
        } else {
            dark = fallbackDark
        }
        let reduceTransparency = UIAccessibility.isReduceTransparencyEnabled
        if self.isDarkMaterial != dark || self.usesReducedTransparency != reduceTransparency {
            self.isDarkMaterial = dark
            self.usesReducedTransparency = reduceTransparency
            if reduceTransparency {
                self.effect = nil
            } else if #available(iOS 13.0, *) {
                self.effect = UIBlurEffect(style: dark ? .systemThinMaterialDark : .systemThinMaterialLight)
            } else {
                self.effect = UIBlurEffect(style: dark ? .dark : .light)
            }
        }
        self.sheen.isHidden = reduceTransparency
        self.contentView.backgroundColor = reduceTransparency ? resolvedFill : resolvedFill.withAlphaComponent(0.34)
        if self.shapeView.image !== shape {
            self.shapeView.image = shape
            self.updateMask()
        }
    }

    private func updateMask() {
        self.shapeView.frame = self.bounds
        self.mask = self.shapeView
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if self.shapeView.frame != self.bounds {
            self.updateMask()
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.sheen.frame = self.contentView.bounds
        CATransaction.commit()
    }
}
