import Foundation
import AppBundle

private enum KyoGramLocalizedResources {
    private static let bundle = getAppBundle()
    private static let localizationNames: [String: String] = {
        var result: [String: String] = [:]
        for name in bundle.localizations {
            if let tag = KyoGramLocalization.canonicalTag(name) {
                result[tag] = name
            }
        }
        return result
    }()
    private static let lock = NSLock()
    private static var tables: [String: [String: String]] = [:]

    static func value(tag: String, key: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        if let table = tables[tag] { return table[key] }

        var table: [String: String] = [:]
        if let name = localizationNames[tag],
           let url = bundle.resourceURL?.appendingPathComponent(name + ".lproj", isDirectory: true).appendingPathComponent("KyoGram.strings"),
           let data = try? Data(contentsOf: url),
           let strings = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: String] {
            table = strings
        }
        tables[tag] = table
        return table[key]
    }
}

public extension PresentationStrings {
    /// Brand-only names stay intact. Shared by both icon pickers; UIKit IDs
    /// are never localized or persisted as translated text.
    func kyoAppIconTitle(_ variant: String) -> String {
        switch variant {
        case "Classic": return self.Appearance_AppIconClassic
        case "Sunset": return self.Appearance_AppIconNew1
        case "Frost": return self.kyoText("AppIcon.Frost", "Frost", "Иней")
        case "Spring": return self.kyoText("AppIcon.Spring", "Spring", "Весна")
        case "Summer": return self.kyoText("AppIcon.Summer", "Summer", "Лето")
        case "Autumn": return self.kyoText("AppIcon.Autumn", "Autumn", "Осень")
        case "Halloween": return self.kyoText("AppIcon.Halloween", "Halloween", "Хэллоуин")
        case "Christmas": return self.kyoText("AppIcon.Christmas", "Christmas", "Рождество")
        default: return variant
        }
    }

    /// Lookup uses `KyoGram.` plus the semantic key. Add new locale text in its KyoGram.strings table.
    func kyoText(_ key: String, _ english: String, _ russian: String, arguments: [String] = []) -> String {
        kyoLocalizedText(key, english, russian, arguments: arguments).text
    }

    /// The resolved language of generated content, which can differ from the selected language.
    func kyoLocalizedText(_ key: String, _ english: String, _ russian: String, arguments: [String] = []) -> (text: String, languageTag: String) {
        KyoGramLocalization.resolve(
            key: key,
            english: english,
            russian: russian,
            arguments: arguments,
            primary: self.primaryComponent.languageCode,
            primaryStrings: self.primaryComponent.dict,
            secondary: self.secondaryComponent?.languageCode,
            secondaryStrings: self.secondaryComponent?.dict ?? [:],
            bundled: { KyoGramLocalizedResources.value(tag: $0, key: $1) }
        )
    }
}

/// For the small set of fatal startup notices where Telegram's settings cannot yet be opened.
public func kyoStartupText(_ key: String, _ english: String, _ russian: String, arguments: [String] = []) -> String {
    KyoGramLocalization.resolve(
        key: key,
        english: english,
        russian: russian,
        arguments: arguments,
        primary: getAppBundle().preferredLocalizations.first ?? "en",
        primaryStrings: [:],
        secondary: nil,
        secondaryStrings: [:],
        bundled: { KyoGramLocalizedResources.value(tag: $0, key: $1) }
    ).text
}
