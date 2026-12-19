import Foundation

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
    case appearance, privacy, chats, folders, media, tools

    var title: AstroSettingsLabel {
        switch self {
        case .appearance: return .init("Appearance", "Внешний вид")
        case .privacy: return .init("Privacy & Activity", "Приватность и активность")
        case .chats: return .init("Messages & Gestures", "Сообщения и жесты")
        case .folders: return .init("Chat List & Folders", "Список чатов и папки")
        case .media: return .init("Media & Calls", "Медиа и звонки")
        case .tools: return .init("Tools & System", "Инструменты и система")
        }
    }

    var symbol: String {
        switch self {
        case .appearance: return "paintpalette.fill"
        case .privacy: return "hand.raised.fill"
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .folders: return "folder.fill"
        case .media: return "play.rectangle.fill"
        case .tools: return "slider.horizontal.3"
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
