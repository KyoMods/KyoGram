import Foundation

public enum AstroChatListOption: String, CaseIterable {
    case hideAllChatsTab, compactFolderTitles, rememberFolder, compactRows, compactPreview
    case disableSwipes, hideDeleteSwipe, hideStoryStrip, confirmOpeningStory
    case searchClockAndWeek, readingRows
}

public struct AstroChatListAppearance: Equatable {
    public let compactRows: Bool
    public let compactPreview: Bool
    public let disableSwipes: Bool
    public let hideDeleteSwipe: Bool
    public let readingRows: Bool
}

/// The native body keeps its existing content, badges, avatar and intrinsic font.
/// This plan only reserves nonoverlapping room for the original time and status.
public struct AstroChatListReadingFooter: Equatable {
    public let top: CGFloat
    public let height: CGFloat
    public let rowHeight: CGFloat

    public var midY: CGFloat { return self.top + self.height * 0.5 }

    public static func canUse(contentWidth: CGFloat, timeWidth: CGFloat, nativeStatusWidth: CGFloat) -> Bool {
        guard contentWidth.isFinite, timeWidth.isFinite, nativeStatusWidth.isFinite,
              contentWidth >= 120.0, timeWidth > 0.0, nativeStatusWidth >= 0.0 else { return false }
        return timeWidth + nativeStatusWidth + 8.0 <= contentWidth
    }

    public static func layout(nativeBodyHeight: CGFloat, visibleContentBottom: CGFloat, timeHeight: CGFloat, nativeAccessoryHeight: CGFloat, fontSize: CGFloat) -> Self? {
        let dimensions = [nativeBodyHeight, visibleContentBottom, timeHeight, nativeAccessoryHeight, fontSize]
        guard dimensions.allSatisfy({ $0.isFinite && $0 >= 0.0 }), timeHeight > 0.0 else { return nil }
        let gap = max(4.0, ceil(fontSize * 0.25))
        let top = ceil(max(nativeBodyHeight - gap, visibleContentBottom) + gap)
        let height = ceil(max(timeHeight, nativeAccessoryHeight))
        let rowHeight = ceil(top + height + gap)
        guard rowHeight.isFinite else { return nil }
        return Self(top: top, height: height, rowHeight: rowHeight)
    }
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
        return AstroChatListAppearance(compactRows: self[.compactRows], compactPreview: self[.compactPreview], disableSwipes: self[.disableSwipes], hideDeleteSwipe: self[.hideDeleteSwipe], readingRows: self[.readingRows])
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
