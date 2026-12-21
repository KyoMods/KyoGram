import UIKit

/// A non-interactive material behind native message content. Unlike masking a generic
/// enclosing view, masking UIVisualEffectView itself lets UIKit mask its backdrop, too.
final class TextBubbleGlassView: UIVisualEffectView {
    private let shapeView = UIImageView()
    private let sheen = CAGradientLayer()
    private var isDarkMaterial: Bool?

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

    func update(shape: UIImage, fill: UIColor, text: UIColor, fallbackDark: Bool) {
        // An outgoing bubble can have white text even in a light presentation.
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        let dark: Bool
        if text.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            dark = 0.2126 * red + 0.7152 * green + 0.0722 * blue > 0.55
        } else {
            dark = fallbackDark
        }
        if self.isDarkMaterial != dark {
            self.isDarkMaterial = dark
            if #available(iOS 13.0, *) {
                self.effect = UIBlurEffect(style: dark ? .systemThinMaterialDark : .systemThinMaterialLight)
            } else {
                self.effect = UIBlurEffect(style: dark ? .dark : .light)
            }
        }
        self.contentView.backgroundColor = fill.withAlphaComponent(0.34)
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
