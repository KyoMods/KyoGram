import UIKit
import Display
import ItemListUI
import SwiftSignalKit

struct AstroSettingsScreenActions {
    let update: (Int, Bool) -> Void
    let search: (String) -> Void
    let expand: (AstroSettingsGroup?) -> Void
    let endEditing: () -> Void
    let heroMotion: Signal<Bool, NoError>
    let tapHero: () -> Void
}

extension AstroSettingsScreenEntry: ItemListNodeEntry {
    func item(presentationData data: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let actions = arguments as! AstroSettingsScreenActions
        let russian = data.strings.baseLanguageCode.hasPrefix("ru")
        switch self {
        case let .hero(version, contentSize):
            return AstroSettingsHeroItem(data: data, version: version, contentSize: contentSize, section: self.section, motion: actions.heroMotion, tapped: actions.tapHero)
        case let .search(query):
            let mark = NSTextAttachment()
            mark.image = UIImage(systemName: "magnifyingglass")?.withTintColor(data.theme.list.itemSecondaryTextColor, renderingMode: .alwaysOriginal)
            mark.bounds = CGRect(x: 0, y: -2, width: 16, height: 16)
            return ItemListSingleLineInputItem(presentationData: data, systemStyle: astroSettingsSystemStyle(), title: NSAttributedString(attachment: mark), text: query, placeholder: russian ? "Поиск в этом меню" : "Search this menu", type: .regular(capitalization: false, autocorrection: false), returnKeyType: .search, spacing: 9, clearType: .always, maxLength: 160, sectionId: self.section, textUpdated: actions.search, action: actions.endEditing)
        case let .group(group, expanded, _):
            let label = expanded ? (russian ? "Свернуть" : "Collapse") : ""
            return ItemListDisclosureItem(presentationData: data, systemStyle: astroSettingsSystemStyle(), icon: AstroSettingsIcons.icon(group), title: group.title.display(russian), label: label, sectionId: self.section, style: .blocks, disclosureStyle: expanded ? .none : .arrow, action: {
                actions.endEditing()
                actions.expand(expanded ? nil : group)
            })
        case let .resultHeading(group):
            return ItemListSectionHeaderItem(presentationData: data, text: group.title.display(russian), sectionId: self.section)
        case let .setting(row):
            return row.item(presentationData: data, arguments: actions.update)
        case .noMatches:
            return ItemListTextItem(presentationData: data, text: .plain(russian ? "В этом меню ничего не найдено. Попробуйте другое слово." : "No matches in this menu. Try another word."), sectionId: self.section, textSize: .larger, textAlignment: .center)
        }
    }
}

private enum AstroSettingsIcons {
    private static let icons: [AstroSettingsGroup: UIImage] = {
        var images: [AstroSettingsGroup: UIImage] = [:]
        for group in AstroSettingsGroup.allCases {
            let color: UIColor
            switch group {
            case .appearance: color = UIColor(rgb: 0x7461BD)
            case .privacy: color = UIColor(rgb: 0x207A78)
            case .chats: color = UIColor(rgb: 0x416CBC)
            case .folders: color = UIColor(rgb: 0x9B6827)
            case .media: color = UIColor(rgb: 0xA94D72)
            case .tools: color = UIColor(rgb: 0x586579)
            }
            let size = CGSize(width: 29, height: 29)
            images[group] = UIGraphicsImageRenderer(size: size).image { _ in
                color.setFill()
                UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 8).fill()
                if let symbol = UIImage(systemName: group.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold))?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                    symbol.draw(at: CGPoint(x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2))
                }
            }
        }
        return images
    }()

    static func icon(_ group: AstroSettingsGroup) -> UIImage? { self.icons[group] }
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
