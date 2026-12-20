import UIKit
import AsyncDisplayKit
import Display
import ItemListUI
import SwiftSignalKit

/// A normal scrolling item, not an overlay pinned over the first settings row.
final class AstroSettingsHeroItem: ListViewItem, ItemListItem {
    let data: ItemListPresentationData
    let version: String?
    let contentSize: String
    let sectionId: ItemListSectionId
    let motion: Signal<Bool, NoError>
    let tapped: () -> Void
    let isAlwaysPlain = true
    let requestsNoInset = true
    let selectable = true
    let approximateHeight: CGFloat = 172

    init(data: ItemListPresentationData, version: String?, contentSize: String, section: ItemListSectionId, motion: Signal<Bool, NoError>, tapped: @escaping () -> Void) {
        self.data = data
        self.version = version
        self.contentSize = contentSize
        self.sectionId = section
        self.motion = motion
        self.tapped = tapped
    }

    func selected(listView: ListView) {
        listView.clearHighlightAnimated(false)
        self.tapped()
    }

    func nodeConfiguredForParams(async: @escaping (@escaping () -> Void) -> Void, params: ListViewItemLayoutParams, synchronousLoads: Bool, neighbors: ListViewItemNeighbors, completion: @escaping (ListViewItemNode, @escaping () -> (Signal<Void, NoError>?, (ListViewItemApply) -> Void)) -> Void) {
        Queue.mainQueue().async {
            let node = AstroSettingsHeroNode()
            let (layout, apply) = node.layout(self, params: params)
            node.contentSize = layout.contentSize
            node.insets = layout.insets
            completion(node, { (nil, { _ in apply() }) })
        }
    }

    func updateNode(async: @escaping (@escaping () -> Void) -> Void, node: @escaping () -> ListViewItemNode, params: ListViewItemLayoutParams, neighbors: ListViewItemNeighbors, animation: ListViewItemUpdateAnimation, completion: @escaping (ListViewItemNodeLayout, @escaping (ListViewItemApply) -> Void) -> Void) {
        Queue.mainQueue().async {
            guard let node = node() as? AstroSettingsHeroNode else { assertionFailure(); return }
            let (layout, apply) = node.layout(self, params: params)
            completion(layout, { _ in apply() })
        }
    }
}

private final class AstroSettingsHeroNode: ListViewItemNode {
    private let mark = AstroOrbitView(frame: .zero)
    private let motionDisposable = MetaDisposable()
    private weak var boundMotion: Signal<Bool, NoError>?
    private var attached = false

    override var visibility: ListViewItemNodeVisibility { didSet { self.updateViewport() } }

    override func didEnterHierarchy() {
        super.didEnterHierarchy()
        self.attached = true
        self.updateViewport()
    }

    override func didExitHierarchy() {
        super.didExitHierarchy()
        self.attached = false
        self.updateViewport()
    }

    deinit { self.motionDisposable.dispose() }

    private func updateViewport() {
        if self.attached, case let .visible(fraction, rect) = self.visibility {
            self.mark.inViewport = fraction > 0 && rect.intersects(self.mark.frame)
        } else {
            self.mark.inViewport = false
        }
    }

    private let title = UILabel()
    private let version = UILabel()
    private let accessible = AccessibilityAreaNode()

    init() {
        super.init(layerBacked: false)
        self.view.addSubview(self.mark)
        self.addSubnode(self.accessible)
        for label in [self.title, self.version] {
            label.numberOfLines = 0
            label.textAlignment = .center
            label.isAccessibilityElement = false
            label.isUserInteractionEnabled = false
            self.view.addSubview(label)
        }
    }

    func layout(_ item: AstroSettingsHeroItem, params: ListViewItemLayoutParams) -> (ListViewItemNodeLayout, () -> Void) {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(rawValue: item.contentSize))
        let base = item.data.fontSize.itemListBaseFontSize
        func font(_ size: CGFloat, _ style: UIFont.TextStyle, _ weight: UIFont.Weight) -> UIFont {
            let scaled = UIFontMetrics(forTextStyle: style).scaledValue(for: size, compatibleWith: traits)
            return .systemFont(ofSize: max(scaled, size * base / 17), weight: weight)
        }

        let nameFont = font(27, .title1, .bold)
        let versionFont = font(14, .subheadline, .medium)
        let x = params.leftInset + 16
        let width = max(1, params.width - x - params.rightInset - 16)
        func height(_ string: String, font: UIFont) -> CGFloat {
            ceil((string as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil).height)
        }
        let markWidth = min(132, width)
        let markFrame = CGRect(x: x + (width - markWidth) / 2, y: 4, width: markWidth, height: markWidth * 100 / 132)
        let nameFrame = CGRect(x: x, y: markFrame.maxY, width: width, height: height("KyoGram", font: nameFont))
        let versionFrame = CGRect(x: x, y: nameFrame.maxY + 3, width: width, height: item.version.map { height($0, font: versionFont) } ?? 0)
        let size = CGSize(width: params.width, height: (item.version == nil ? nameFrame.maxY : versionFrame.maxY) + 18)
        return (ListViewItemNodeLayout(contentSize: size, insets: .zero), { [weak self] in
            guard let self else { return }
            self.mark.dark = item.data.theme.overallDarkAppearance
            self.mark.frame = markFrame
            self.updateViewport()
            if self.boundMotion !== item.motion {
                self.boundMotion = item.motion
                self.motionDisposable.set((item.motion |> deliverOnMainQueue).startStrict(next: { [weak self] allowed in
                    self?.mark.screenAllowsMotion = allowed
                }))
            }
            self.title.font = nameFont
            self.title.textColor = item.data.theme.list.itemPrimaryTextColor
            self.title.text = "KyoGram"
            self.title.frame = nameFrame
            self.version.font = versionFont
            self.version.textColor = item.data.theme.list.itemSecondaryTextColor
            self.version.text = item.version
            self.version.frame = versionFrame
            self.accessible.frame = CGRect(origin: .zero, size: size)
            self.accessible.accessibilityLabel = "KyoGram"
            let language = AstroSettingsLanguage(strings: item.data.strings)
            let prefix = language.text("Settings.Version", "Version", "Версия")
            self.accessible.accessibilityValue = item.version.map { "\(prefix) \($0)" }
            self.accessible.accessibilityTraits = [.button, .header]
            self.accessible.activate = { item.tapped(); return true }
        })
    }
}
