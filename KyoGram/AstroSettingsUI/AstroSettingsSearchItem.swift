import UIKit
import Display
import ItemListUI
import SwiftSignalKit

/// A normal scrolling row so filtering the menu doesn't replace the first responder.
final class AstroSettingsSearchItem: ListViewItem, ItemListItem {
    let data: ItemListPresentationData
    let query: String
    let sectionId: ItemListSectionId
    let update: (String) -> Void
    let submit: () -> Void
    let isAlwaysPlain = true
    let requestsNoInset = true

    init(data: ItemListPresentationData, query: String, section: ItemListSectionId, update: @escaping (String) -> Void, submit: @escaping () -> Void) {
        self.data = data
        self.query = query
        self.sectionId = section
        self.update = update
        self.submit = submit
    }

    func nodeConfiguredForParams(async: @escaping (@escaping () -> Void) -> Void, params: ListViewItemLayoutParams, synchronousLoads: Bool, neighbors: ListViewItemNeighbors, completion: @escaping (ListViewItemNode, @escaping () -> (Signal<Void, NoError>?, (ListViewItemApply) -> Void)) -> Void) {
        Queue.mainQueue().async {
            let node = AstroSettingsSearchNode()
            let (layout, apply) = node.layout(self, params: params)
            node.contentSize = layout.contentSize
            node.insets = layout.insets
            completion(node, { (nil, { _ in apply() }) })
        }
    }

    func updateNode(async: @escaping (@escaping () -> Void) -> Void, node: @escaping () -> ListViewItemNode, params: ListViewItemLayoutParams, neighbors: ListViewItemNeighbors, animation: ListViewItemUpdateAnimation, completion: @escaping (ListViewItemNodeLayout, @escaping (ListViewItemApply) -> Void) -> Void) {
        Queue.mainQueue().async {
            guard let node = node() as? AstroSettingsSearchNode else { assertionFailure(); return }
            let (layout, apply) = node.layout(self, params: params)
            completion(layout, { _ in apply() })
        }
    }
}

private final class AstroSettingsSearchField: UITextField {
    let caption = UILabel()
    let loupe = UIImageView()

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

    override func layoutSubviews() {
        super.layoutSubviews()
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
        let animateFocus = focusChanged && !geometryChanged && window != nil && !UIAccessibility.isReduceMotionEnabled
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
        let apply = {
            self.loupe.frame = iconFrame
            self.caption.frame = labelFrame
            self.caption.alpha = idle ? 1 : 0
        }
        if animateFocus {
            // The very same loupe travels in both directions. Starting from the
            // presentation position keeps a quick focus/cancel/focus continuous.
            UIView.animate(withDuration: 0.22, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseInOut], animations: apply)
        } else {
            // Initial placement, rotation, RTL/font changes and Reduce Motion
            // are geometry updates, not focus transitions.
            loupe.layer.removeAllAnimations()
            caption.layer.removeAllAnimations()
            UIView.performWithoutAnimation(apply)
        }
    }
}

private final class AstroSettingsSearchNode: ListViewItemNode {
    private let field = AstroSettingsSearchField(frame: .zero)
    private var item: AstroSettingsSearchItem?

    init() {
        super.init(layerBacked: false)
        view.addSubview(field)
        field.addTarget(self, action: #selector(textChanged), for: .editingChanged)
        field.addTarget(self, action: #selector(submitted), for: .editingDidEndOnExit)
    }

    @objc private func textChanged() {
        guard field.markedTextRange == nil else { return }
        let query = field.text ?? ""
        if query.count > 160 { field.text = String(query.prefix(160)) }
        item?.update(field.text ?? "")
    }

    @objc private func submitted() { item?.submit() }

    func layout(_ item: AstroSettingsSearchItem, params: ListViewItemLayoutParams) -> (ListViewItemNodeLayout, () -> Void) {
        let font = UIFontMetrics(forTextStyle: .body).scaledFont(for: .systemFont(ofSize: item.data.fontSize.itemListBaseFontSize))
        let height = max(44, ceil(font.lineHeight) + 16)
        let x = params.leftInset + 16
        let bounds = CGRect(x: x, y: 2, width: max(1, params.width - x - params.rightInset - 16), height: height)
        let layout = ListViewItemNodeLayout(contentSize: CGSize(width: params.width, height: height + 12), insets: .zero)
        return (layout, { [weak self] in
            guard let self else { return }
            self.item = item
            let field = self.field
            let colors = item.data.theme.rootController.navigationSearchBar
            field.backgroundColor = colors.inputFillColor
            field.textColor = colors.inputTextColor
            field.tintColor = colors.accentColor
            field.keyboardAppearance = item.data.theme.rootController.keyboardColor.keyboardAppearance
            field.caption.text = item.data.strings.Common_Search
            field.accessibilityLabel = item.data.strings.Common_Search
            field.caption.textColor = colors.inputPlaceholderTextColor
            field.caption.font = font
            field.font = font
            field.loupe.tintColor = colors.inputIconColor
            field.loupe.image = AstroSettingsIcons.loupe
            if !field.isFirstResponder && field.text != item.query { field.text = item.query }
            field.frame = bounds
            field.setNeedsLayout()
        })
    }
}
