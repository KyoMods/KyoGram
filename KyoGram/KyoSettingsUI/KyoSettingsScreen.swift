import UIKit
import AppBundle
import Display
import ItemListUI
import SwiftSignalKit

struct KyoSettingsScreenActions {
    let update: (Int, Bool) -> Void
    let search: (String) -> Void
    let openGroup: (KyoSettingsGroup) -> Void
    let endEditing: () -> Void
    let reduceMotion: () -> Bool
    let tapHero: () -> Void
    let groupBadge: (KyoSettingsGroup, KyoSettingsLanguage) -> String
    let entryStatus: (KyoSettingsEntry, KyoSettingsLanguage) -> String
}

extension KyoSettingsScreenEntry: ItemListNodeEntry {
    func item(presentationData data: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let actions = arguments as! KyoSettingsScreenActions
        let language = KyoSettingsLanguage(strings: data.strings)
        switch self {
        case let .hero(version, contentSize):
            return KyoSettingsHeroItem(data: data, version: version, contentSize: contentSize, section: self.section, tapped: actions.tapHero)
        case let .search(query):
            return KyoSettingsSearchItem(data: data, query: query, section: self.section, update: actions.search, submit: actions.endEditing, reduceMotion: actions.reduceMotion)
        case let .group(group, _):
            let ink = KyoSettingsIcons.outlineColor(background: data.theme.list.itemBlocksBackgroundColor, underlay: data.theme.list.blocksBackgroundColor, primary: data.theme.list.itemPrimaryTextColor)
            let badge = actions.groupBadge(group, language)
            let subtitle = group.subtitle.display(language)
            return ItemListDisclosureItem(
                presentationData: data,
                systemStyle: kyoSettingsSystemStyle(),
                icon: KyoSettingsIcons.icon(group, color: ink),
                title: group.title.display(language),
                label: badge,
                labelStyle: .text,
                additionalDetailLabel: subtitle,
                sectionId: self.section,
                style: .blocks,
                action: { actions.openGroup(group) }
            )
        case let .resultHeading(group):
            let ink = KyoSettingsIcons.outlineColor(background: data.theme.list.itemBlocksBackgroundColor, underlay: data.theme.list.blocksBackgroundColor, primary: data.theme.list.itemPrimaryTextColor)
            return ItemListDisclosureItem(
                presentationData: data,
                systemStyle: kyoSettingsSystemStyle(),
                icon: KyoSettingsIcons.icon(group, color: ink),
                title: group.title.display(language),
                label: "",
                sectionId: self.section,
                style: .blocks,
                action: { actions.openGroup(group) }
            )
        case let .sectionHeader(section):
            let text = section.title?.display(language) ?? ""
            return ItemListSectionHeaderItem(presentationData: data, text: text, sectionId: self.section)
        case let .setting(row):
            return row.item(presentationData: data, arguments: actions)
        case .noMatches:
            return ItemListTextItem(presentationData: data, text: .plain(language.text("Settings.NoMatchesInThisMenuTry", "No matches in this menu. Try another word.", "В этом меню ничего не найдено. Попробуйте другое слово.")), sectionId: self.section, textSize: .larger, textAlignment: .center)
        }
    }
}

enum KyoSettingsIcons {
    private static let tinted: NSCache<NSString, UIImage> = {
        let images = NSCache<NSString, UIImage>()
        images.countLimit = 64
        return images
    }()

    static let loupe = (UIImage(bundleImageName: "KyoSettings/search") ?? UIImage(systemName: "magnifyingglass"))?.withRenderingMode(.alwaysTemplate)

    static func outlineColor(background: UIColor, underlay: UIColor, primary: UIColor) -> UIColor {
        UIColor(rgb: KyoSettingsLandingVisuals.outlineRGB(fill: background.rgb, alpha: Double(background.cgColor.alpha), underlay: underlay.rgb, primary: primary.rgb))
    }

    static func icon(_ group: KyoSettingsGroup, color: UIColor) -> UIImage? {
        let names: (asset: String, fallback: String)
        switch group {
        case .appearance: names = ("appearance", "paintbrush")
        case .privacy: names = ("privacy", "eye.slash")
        case .profiles: names = ("profiles", "person.crop.circle")
        case .tabs: names = ("tabs", "square.grid.2x2")
        case .folders: names = ("folders", "folder")
        case .chatList: names = ("chatList", "text.alignleft")
        case .chats: names = ("chats", "bubble.left")
        case .media: names = ("media", "play.rectangle")
        case .tools: names = ("tools", "slider.horizontal.3")
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        format.opaque = false
        let key = "\(names.asset):\(color.rgb):\(format.scale)" as NSString
        if let image = tinted.object(forKey: key) { return image }
        guard let source = UIImage(bundleImageName: "KyoSettings/\(names.asset)") ?? UIImage(systemName: names.fallback) else { return nil }
        // The disclosure row has a layer-backed ASImageNode, not a tinting UIImageView.
        // Draw the alpha mask so vector PDFs and SF Symbols need no cgImage backing.
        let rect = CGRect(origin: .zero, size: source.size)
        let image = UIGraphicsImageRenderer(size: source.size, format: format).image { context in
            context.cgContext.setFillColor(color.cgColor)
            context.cgContext.fill(rect)
            source.withRenderingMode(.alwaysOriginal).draw(in: rect, blendMode: .destinationIn, alpha: 1)
        }.withRenderingMode(.alwaysOriginal)
        tinted.setObject(image, forKey: key)
        return image
    }
}

func kyoSettingsContentSize() -> Signal<String, NoError> {
    return Signal { subscriber in
        let token = NotificationCenter.default.addObserver(forName: UIContentSizeCategory.didChangeNotification, object: nil, queue: .main) { note in
            if let category = note.userInfo?[UIContentSizeCategory.newValueUserInfoKey] as? UIContentSizeCategory {
                subscriber.putNext(category.rawValue)
            } else {
                subscriber.putNext(UIScreen.main.traitCollection.preferredContentSizeCategory.rawValue)
            }
        }
        subscriber.putNext(UIScreen.main.traitCollection.preferredContentSizeCategory.rawValue)
        return ActionDisposable { NotificationCenter.default.removeObserver(token) }
    }
}
