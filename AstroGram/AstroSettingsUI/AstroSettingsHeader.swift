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
        self.logo.cornerRadius = 36.0
        self.logo.setImage(generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Telegram"), color: .white), for: .normal)
        self.logo.addTarget(self, action: #selector(self.tapped), forControlEvents: .touchUpInside)
        self.logo.accessibilityLabel = "Telegram logo"
        self.addSubnode(self.logo)
    }

    @objc private func tapped() {
        self.item.tapped()
    }

    override func updateLayout(layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) -> CGFloat {
        let size: CGFloat = 72.0
        transition.updateFrame(node: self.logo, frame: CGRect(x: floor((layout.size.width - size) / 2.0), y: 20.0, width: size, height: size))
        return 112.0
    }
}
