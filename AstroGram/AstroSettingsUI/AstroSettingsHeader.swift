import UIKit
import AsyncDisplayKit
import Display
import ItemListUI

final class AstroSettingsHeader: ItemListControllerHeaderItem {
    let tapped: () -> Void

    init(tapped: @escaping () -> Void) {
        self.tapped = tapped
    }

    func isEqual(to: ItemListControllerHeaderItem) -> Bool {
        return to is AstroSettingsHeader
    }

    func node(current: ItemListControllerHeaderItemNode?) -> ItemListControllerHeaderItemNode {
        if let current = current as? AstroSettingsHeaderNode {
            current.item = self
            return current
        }
        return AstroSettingsHeaderNode(item: self)
    }
}

private final class AstroSettingsHeaderNode: ItemListControllerHeaderItemNode {
    var item: AstroSettingsHeader
    private let logo = ASButtonNode()

    init(item: AstroSettingsHeader) {
        self.item = item
        super.init()
        self.logo.backgroundColor = UIColor(red: 0.16, green: 0.64, blue: 0.88, alpha: 1.0)
        self.logo.cornerRadius = 20.0
        self.logo.clipsToBounds = true
        let plane = UIImage(bundleImageName: "telegram_plane1")
        if let plane, plane.size.width > 0.0 {
            let size = CGSize(width: 54.0, height: 54.0 * plane.size.height / plane.size.width)
            self.logo.setImage(generateScaledImage(image: plane, size: size, opaque: false), for: .normal)
        }
        self.logo.addTarget(self, action: #selector(self.tapped), forControlEvents: .touchUpInside)
        self.logo.accessibilityLabel = "Telegram logo"
        self.addSubnode(self.logo)
    }

    @objc private func tapped() {
        self.item.tapped()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !self.isHidden, self.alpha > 0.01, self.isUserInteractionEnabled, self.logo.frame.contains(point) else { return nil }
        return self.logo.view.hitTest(self.view.convert(point, to: self.logo.view), with: event)
    }

    override func updateLayout(layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) -> CGFloat {
        let size: CGFloat = 84.0
        let top = (layout.statusBarHeight ?? 20.0) + 44.0 + 24.0
        transition.updateFrame(node: self.logo, frame: CGRect(x: floor((layout.size.width - size) / 2.0), y: top, width: size, height: size))
        return 140.0
    }
}
