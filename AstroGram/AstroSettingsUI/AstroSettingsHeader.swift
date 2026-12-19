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
    let tapped: () -> Void
    let isAlwaysPlain = true
    let requestsNoInset = true
    let selectable = true
    let approximateHeight: CGFloat = 172

    init(data: ItemListPresentationData, version: String?, contentSize: String, section: ItemListSectionId, tapped: @escaping () -> Void) {
        self.data = data
        self.version = version
        self.contentSize = contentSize
        self.sectionId = section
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
    private let mark = ASImageNode()
    private let title = UILabel()
    private let version = UILabel()
    private let accessible = AccessibilityAreaNode()

    init() {
        super.init(layerBacked: false)
        self.mark.isAccessibilityElement = false
        self.mark.isUserInteractionEnabled = false
        self.addSubnode(self.mark)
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
        let markFrame = CGRect(x: x + (width - 132) / 2, y: 4, width: 132, height: 100)
        let nameFrame = CGRect(x: x, y: markFrame.maxY, width: width, height: height("AstroGram", font: nameFont))
        let versionFrame = CGRect(x: x, y: nameFrame.maxY + 3, width: width, height: item.version.map { height($0, font: versionFont) } ?? 0)
        let size = CGSize(width: params.width, height: (item.version == nil ? nameFrame.maxY : versionFrame.maxY) + 18)
        return (ListViewItemNodeLayout(contentSize: size, insets: .zero), { [weak self] in
            guard let self else { return }
            self.mark.image = AstroOrbitArtwork.image(dark: item.data.theme.overallDarkAppearance)
            self.mark.frame = markFrame
            self.title.font = nameFont
            self.title.textColor = item.data.theme.list.itemPrimaryTextColor
            self.title.text = "AstroGram"
            self.title.frame = nameFrame
            self.version.font = versionFont
            self.version.textColor = item.data.theme.list.itemSecondaryTextColor
            self.version.text = item.version
            self.version.frame = versionFrame
            self.accessible.frame = CGRect(origin: .zero, size: size)
            self.accessible.accessibilityLabel = "AstroGram"
            let prefix = item.data.strings.baseLanguageCode.hasPrefix("ru") ? "Версия" : "Version"
            self.accessible.accessibilityValue = item.version.map { "\(prefix) \($0)" }
            self.accessible.accessibilityTraits = [.button, .header]
            self.accessible.activate = { item.tapped(); return true }
        })
    }
}

/// Back arc → cut-crystal core → nearer arc. Two cached renders, no display link,
/// network, external asset, or motion dependency.
private enum AstroOrbitArtwork {
    private static let light = render(dark: false)
    private static let night = render(dark: true)

    static func image(dark: Bool) -> UIImage { dark ? night : light }

    private static func render(dark: Bool) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 132, height: 100)).image { _ in
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            func pigment(_ light: UInt32, _ night: UInt32) -> UIColor {
                UIColor(rgb: dark ? night : light)
            }
            func facet(_ vertices: [CGPoint], _ color: UIColor) {
                guard let first = vertices.first else { return }
                let path = UIBezierPath()
                path.move(to: first)
                for next in vertices.dropFirst() { path.addLine(to: next) }
                path.close()
                color.setFill()
                path.fill()
            }
            let rim = UIBezierPath()
            rim.move(to: point(13, 69))
            rim.addCurve(to: point(118, 27), controlPoint1: point(5, 48), controlPoint2: point(106, 8))
            rim.lineWidth = 2
            pigment(0x788BBC, 0x8FA6D6).setStroke()
            rim.stroke()

            let peak = point(70, 9), west = point(40, 45), east = point(91, 39)
            let ridge = point(62, 49), foot = point(60, 85), heel = point(82, 61)
            facet([peak, west, ridge], pigment(0x91D6ED, 0xB8EDFA))
            facet([peak, ridge, east], pigment(0x4089BF, 0x72BAE6))
            facet([west, foot, ridge], pigment(0x486CA8, 0x6A85C7))
            facet([ridge, foot, heel], pigment(0x34558D, 0x4C659E))
            facet([ridge, heel, east], pigment(0x254872, 0x38577C))
            facet([point(68, 16), point(47, 42), point(58, 34)], pigment(0xC2EFF3, 0xE2FCFB))

            let orbit = UIBezierPath()
            orbit.move(to: point(118, 27))
            orbit.addCurve(to: point(13, 69), controlPoint1: point(128, 45), controlPoint2: point(28, 91))
            orbit.addCurve(to: point(118, 27), controlPoint1: point(23, 85), controlPoint2: point(130, 39))
            orbit.close()
            pigment(0x315783, 0xC0DCF3).setFill()
            orbit.fill()
            let moon = UIBezierPath(ovalIn: CGRect(x: 102, y: 47, width: 6, height: 6))
            pigment(0x69A7CE, 0xD6EBFF).setFill()
            moon.fill()
        }
    }
}
