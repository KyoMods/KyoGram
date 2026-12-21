import Foundation

/// KyoGram's own settings copy follows Telegram's selected language, not the device region.
struct AstroSettingsLanguage {
    typealias Resolver = (String, String, String, [String]) -> String
    let isRussian: Bool
    private let resolve: Resolver?

    private static func family(_ code: String) -> String {
        String(code.lowercased().prefix(while: { $0 != "-" && $0 != "_" }))
    }

    /// The base language can be different from the one selected in Telegram.
    /// Preserve the legacy RU/EN API for external users without PresentationStrings.
    static func resolvedCode(primary: String, base: String) -> String {
        switch family(primary) {
        case "ru", "en": return primary
        default: return base
        }
    }

    init(languageCode: String, resolve: Resolver? = nil) {
        self.isRussian = Self.family(languageCode) == "ru"
        self.resolve = resolve
    }

    func text(_ key: String, _ english: String, _ russian: String, arguments: [String] = []) -> String {
        if let resolve {
            return resolve(key, english, russian, arguments)
        }
        // The resolver-free path is only for legacy title callers and host tests.
        return self.isRussian ? russian : english
    }
}

private let astroSettingsTitleLabel = AstroSettingsLabel("Settings.Title", "KyoGram Settings", "Настройки KyoGram")

public func astroSettingsTitle(languageCode: String) -> String {
    astroSettingsTitleLabel.display(AstroSettingsLanguage(languageCode: languageCode))
}

func astroSettingsTitle(language: AstroSettingsLanguage) -> String {
    astroSettingsTitleLabel.display(language)
}

struct AstroSettingsLabel {
    let key: String
    let english: String
    let russian: String

    init(_ key: String, _ english: String, _ russian: String) {
        self.key = key
        self.english = english
        self.russian = russian
    }

    func display(_ language: AstroSettingsLanguage) -> String { language.text(self.key, self.english, self.russian) }
}

enum AstroSettingsGroup: Int, CaseIterable {
    case appearance, privacy, profiles, tabs, folders, chatList, chats, media, tools

    var title: AstroSettingsLabel {
        switch self {
        case .appearance: return .init("Settings.Appearance", "Appearance", "Внешний вид")
        case .privacy: return .init("Settings.GhostModePrivacy", "Ghost Mode & Privacy", "Режим призрака и приватность")
        case .chats: return .init("Settings.MessagesGestures", "Messages & Gestures", "Сообщения и жесты")
        case .profiles: return .init("Settings.Profiles", "Profiles", "Профили")
        case .tabs: return .init("Settings.Tabs", "Tabs", "Вкладки")
        case .folders: return .init("Settings.Folders", "Folders", "Папки")
        case .chatList: return .init("Settings.ChatList", "Chat List", "Список чатов")
        case .media: return .init("Settings.MediaCalls", "Media & Calls", "Медиа и звонки")
        case .tools: return .init("Settings.ToolsSystem", "Tools & System", "Инструменты и система")
        }
    }

}

struct AstroSettingsSearch {
    let terms: [String]
    var isEmpty: Bool { self.terms.isEmpty }

    init(_ query: String) {
        self.terms = Self.fold(query).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    func matches(_ labels: [AstroSettingsLabel], language: AstroSettingsLanguage? = nil) -> Bool {
        let corpus = Self.fold(labels.flatMap { label -> [String] in
            var values = [label.english, label.russian]
            if let language { values.append(label.display(language)) }
            return values
        }.joined(separator: " "))
        // Avoid matching the profile abbreviations inside unrelated words
        // ("ID" in "provide" or "hide"). Longer queries still accept prefixes.
        return self.terms.allSatisfy { term in
            if term == "id" || term == "dc" {
                return corpus.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { $0 == term }
            }
            return corpus.contains(term)
        }
    }

    private static func fold(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Keep a missing marketing version or build number missing, never fabricate one.
    static func versionLine(_ info: [String: Any]?) -> String? {
        func value(_ key: String) -> String? {
            guard let raw = info?[key] as? String else { return nil }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        let version = value("CFBundleShortVersionString")
        let build = value("CFBundleVersion")
        switch (version, build) {
        case let (version?, build?): return "\(version) (\(build))"
        case let (version?, nil): return version
        case let (nil, build?): return build
        case (nil, nil): return nil
        }
    }
}
