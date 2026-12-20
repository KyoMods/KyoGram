import Foundation

/// KyoGram's own settings copy follows Telegram's selected language, not the device region.
struct AstroSettingsLanguage {
    let isRussian: Bool

    private static func family(_ code: String) -> String {
        String(code.lowercased().prefix(while: { $0 != "-" && $0 != "_" }))
    }

    /// The base language can be different from the one selected in Telegram.
    /// A named custom pack without RU/EN in its tag inherits its base pack.
    static func resolvedCode(primary: String, base: String) -> String {
        switch family(primary) {
        case "ru", "en": return primary
        default: return base
        }
    }

    init(languageCode: String) {
        self.isRussian = Self.family(languageCode) == "ru"
    }

    func text(_ english: String, _ russian: String) -> String {
        self.isRussian ? russian : english
    }
}

public func astroSettingsTitle(languageCode: String) -> String {
    AstroSettingsLanguage(languageCode: languageCode).text("KyoGram Settings", "Настройки KyoGram")
}

struct AstroSettingsLabel {
    let english: String
    let russian: String

    init(_ english: String, _ russian: String) {
        self.english = english
        self.russian = russian
    }

    func display(_ russian: Bool) -> String { russian ? self.russian : self.english }
}

enum AstroSettingsGroup: Int, CaseIterable {
    case appearance, privacy, profiles, tabs, folders, chatList, chats, media, tools

    var title: AstroSettingsLabel {
        switch self {
        case .appearance: return .init("Appearance", "Внешний вид")
        case .privacy: return .init("Ghost Mode & Privacy", "Режим призрака и приватность")
        case .chats: return .init("Messages & Gestures", "Сообщения и жесты")
        case .profiles: return .init("Profiles", "Профили")
        case .tabs: return .init("Tabs", "Вкладки")
        case .folders: return .init("Folders", "Папки")
        case .chatList: return .init("Chat List", "Список чатов")
        case .media: return .init("Media & Calls", "Медиа и звонки")
        case .tools: return .init("Tools & System", "Инструменты и система")
        }
    }

}

struct AstroSettingsSearch {
    let terms: [String]
    var isEmpty: Bool { self.terms.isEmpty }

    init(_ query: String) {
        self.terms = Self.fold(query).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    func matches(_ labels: [AstroSettingsLabel]) -> Bool {
        let corpus = Self.fold(labels.flatMap { [$0.english, $0.russian] }.joined(separator: " "))
        return self.terms.allSatisfy(corpus.contains)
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
