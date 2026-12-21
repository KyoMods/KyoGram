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
    let reduceMotion: () -> Bool
    let isAlwaysPlain = true
    let requestsNoInset = true

    init(data: ItemListPresentationData, query: String, section: ItemListSectionId, update: @escaping (String) -> Void, submit: @escaping () -> Void, reduceMotion: @escaping () -> Bool) {
        self.data = data
        self.query = query
        self.sectionId = section
        self.update = update
        self.submit = submit
        self.reduceMotion = reduceMotion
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
            field.reduceMotion = item.reduceMotion
            let colors = item.data.theme.rootController.navigationSearchBar
            field.backgroundColor = colors.inputFillColor
            field.ink = .init(
                listBackground: item.data.theme.list.blocksBackgroundColor,
                fallbackBackground: item.data.theme.rootController.navigationBar.opaqueBackgroundColor,
                primary: item.data.theme.list.itemPrimaryTextColor,
                query: colors.inputTextColor, caption: colors.inputPlaceholderTextColor, icon: colors.inputIconColor
            )
            field.tintColor = colors.accentColor
            field.keyboardAppearance = item.data.theme.rootController.keyboardColor.keyboardAppearance
            field.caption.text = item.data.strings.Common_Search
            field.accessibilityLabel = item.data.strings.Common_Search
            field.caption.font = font
            field.font = font
            field.loupe.image = AstroSettingsIcons.loupe
            if !field.isFirstResponder && field.text != item.query { field.text = item.query }
            field.frame = bounds
            field.setNeedsLayout()
        })
    }
}
