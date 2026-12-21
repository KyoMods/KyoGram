import UIKit
import AppBundle
import Display
import ItemListUI
import SwiftSignalKit

struct AstroSettingsScreenActions {
    let update: (Int, Bool) -> Void
    let search: (String) -> Void
    let openGroup: (AstroSettingsGroup) -> Void
    let endEditing: () -> Void
    let reduceMotion: () -> Bool
    let heroMotion: Signal<Bool, NoError>
    let tapHero: () -> Void
}

extension AstroSettingsScreenEntry: ItemListNodeEntry {
    func item(presentationData data: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let actions = arguments as! AstroSettingsScreenActions
        let language = AstroSettingsLanguage(strings: data.strings)
        switch self {
        case let .hero(version, contentSize):
            return AstroSettingsHeroItem(data: data, version: version, contentSize: contentSize, section: self.section, motion: actions.heroMotion, tapped: actions.tapHero)
        case let .search(query):
            return AstroSettingsSearchItem(data: data, query: query, section: self.section, update: actions.search, submit: actions.endEditing, reduceMotion: actions.reduceMotion)
        case let .group(group, _), let .resultHeading(group):
            let ink = AstroSettingsIcons.outlineColor(background: data.theme.list.itemBlocksBackgroundColor, underlay: data.theme.list.blocksBackgroundColor, primary: data.theme.list.itemPrimaryTextColor)
            return ItemListDisclosureItem(presentationData: data, systemStyle: astroSettingsSystemStyle(), icon: AstroSettingsIcons.icon(group, color: ink), title: group.title.display(language), label: "", sectionId: self.section, style: .blocks, action: { actions.openGroup(group) })
        case let .setting(row):
            return row.item(presentationData: data, arguments: actions.update)
        case .noMatches:
            return ItemListTextItem(presentationData: data, text: .plain(language.text("Settings.NoMatchesInThisMenuTry", "No matches in this menu. Try another word.", "В этом меню ничего не найдено. Попробуйте другое слово.")), sectionId: self.section, textSize: .larger, textAlignment: .center)
        }
    }
}

enum AstroSettingsIcons {
    private static let tinted: NSCache<NSString, UIImage> = {
        let images = NSCache<NSString, UIImage>()
        images.countLimit = 64
        return images
    }()

    static let loupe = (UIImage(bundleImageName: "KyoSettings/search") ?? UIImage(systemName: "magnifyingglass"))?.withRenderingMode(.alwaysTemplate)

    static func outlineColor(background: UIColor, underlay: UIColor, primary: UIColor) -> UIColor {
        UIColor(rgb: AstroSettingsLandingVisuals.outlineRGB(fill: background.rgb, alpha: Double(background.cgColor.alpha), underlay: underlay.rgb, primary: primary.rgb))
    }

    static func icon(_ group: AstroSettingsGroup, color: UIColor) -> UIImage? {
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

func astroSettingsContentSize() -> Signal<String, NoError> {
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
