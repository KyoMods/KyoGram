import Foundation

public enum AstroChatListOption: String, CaseIterable {
    case hideAllChatsTab, compactFolderTitles, rememberFolder, compactRows, compactPreview
    case disableSwipes, hideDeleteSwipe, hideStoryStrip, confirmOpeningStory
    case searchClockAndWeek
}

public struct AstroChatListAppearance: Equatable {
    public let compactRows: Bool
    public let compactPreview: Bool
    public let disableSwipes: Bool
    public let hideDeleteSwipe: Bool
}

public struct AstroChatListPreferences {
    public static let didChange = Notification.Name("AstroGram.chatListPreferencesDidChange")
    public static let allChatsId = Int32.min
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public subscript(option: AstroChatListOption) -> Bool {
        get { self.defaults.bool(forKey: "AstroGram.chatList.\(option.rawValue)") }
        nonmutating set {
            guard newValue != self[option] else { return }
            self.defaults.set(newValue, forKey: "AstroGram.chatList.\(option.rawValue)")
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.didChange, object: nil)
            }
        }
    }

    func applyPortableAppearance(compactFolderTitles: Bool, compactRows: Bool, compactPreview: Bool) {
        let values: [(AstroChatListOption, Bool)] = [
            (.compactFolderTitles, compactFolderTitles), (.compactRows, compactRows), (.compactPreview, compactPreview)
        ]
        var changed = false
        for (option, value) in values where self[option] != value {
            self.defaults.set(value, forKey: "AstroGram.chatList.\(option.rawValue)")
            changed = true
        }
        if changed && self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.didChange, object: nil)
        }
    }

    public var appearance: AstroChatListAppearance {
        return AstroChatListAppearance(compactRows: self[.compactRows], compactPreview: self[.compactPreview], disableSwipes: self[.disableSwipes], hideDeleteSwipe: self[.hideDeleteSwipe])
    }

    public func rememberedSelection(accountId: Int64) -> Int32? {
        guard self[.rememberFolder],
              let number = self.defaults.object(forKey: "AstroGram.chatList.lastFolder.\(accountId)") as? NSNumber else { return nil }
        return Int32(exactly: number.int64Value)
    }

    public func rememberSelection(_ id: Int32, accountId: Int64) {
        guard self[.rememberFolder] && self.rememberedSelection(accountId: accountId) != id else { return }
        self.defaults.set(Int(id), forKey: "AstroGram.chatList.lastFolder.\(accountId)")
    }

    public func clearRememberedSelection(accountId: Int64) {
        self.defaults.removeObject(forKey: "AstroGram.chatList.lastFolder.\(accountId)")
    }

    public static func startingSelection(saved: Int32?, available: [Int32]) -> Int32 {
        if let saved, available.contains(saved) { return saved }
        return available.first ?? Self.allChatsId
    }

    public static func compactTitle(_ title: String, maxCharacters: Int = 10) -> String {
        guard maxCharacters > 1, title.count > maxCharacters else { return title }
        return String(title.prefix(maxCharacters - 1)) + "…"
    }
}
