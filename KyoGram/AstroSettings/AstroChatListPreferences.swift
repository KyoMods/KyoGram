import Foundation

public enum AstroChatListOption: String, CaseIterable {
    case hideAllChatsTab, compactFolderTitles, rememberFolder, compactRows, compactPreview
    case disableSwipes, hideDeleteSwipe, hideStoryStrip, confirmOpeningStory
    case searchClockAndWeek, readingRows
}

/// Applies only to a row's reveal controls, not long press, navigation or folder paging.
public enum AstroChatListSwipePolicy: Equatable {
    case standard, withoutDelete, disabled

    public func allows(isDelete: Bool) -> Bool {
        switch self {
        case .standard: return true
        case .withoutDelete: return !isDelete
        case .disabled: return false
        }
    }
}

public struct AstroChatListAppearance: Equatable {
    public let compactRows: Bool
    public let compactPreview: Bool
    public let disableSwipes: Bool
    public let hideDeleteSwipe: Bool
    public let readingRows: Bool

    public var swipePolicy: AstroChatListSwipePolicy {
        return self.disableSwipes ? .disabled : (self.hideDeleteSwipe ? .withoutDelete : .standard)
    }
}

/// Keep startup restoration pending until the account's folder limits are known.
public struct AstroChatListInitialFolderRestore {
    private var pending = true

    public init() {}

    public mutating func recordDeliberateSelection() {
        self.pending = false
    }

    public mutating func take(accountStatusKnown: Bool) -> Bool {
        guard accountStatusKnown, self.pending else { return false }
        self.pending = false
        return true
    }
}

/// KyoGram's optional folder policy. IDs use the same local representation as
/// the legacy chat list; this does not change server filters or their ordering.
public struct AstroChatListFolderPolicy {
    public let hidesAllChats: Bool
    public let selectable: [Int32]

    public init(ordered: [Int32], accessibleCustomCount: Int?, wantsHiddenAllChats: Bool) {
        let allChats = AstroChatListPreferences.allChatsId
        let custom = ordered.filter { $0 != allChats }
        let accessible = Set(custom.prefix(max(0, accessibleCustomCount ?? custom.count)))
        let hidesAllChats = wantsHiddenAllChats && !accessible.isEmpty
        self.hidesAllChats = hidesAllChats
        self.selectable = ordered.filter { $0 == allChats ? !hidesAllChats : accessible.contains($0) }
    }

    /// Keep a valid current folder. On startup, use a valid saved folder. Falling
    /// back from a removed/hidden current folder may retain its previous neighbor.
    public func preferredSelection(current: Int32?, previouslyOrdered: [Int32], remembered: Int32?) -> Int32? {
        if let current {
            if self.selectable.contains(current) { return current }
            if let index = previouslyOrdered.firstIndex(of: current),
               let previous = previouslyOrdered[..<index].reversed().first(where: self.selectable.contains) {
                return previous
            }
        }
        if let remembered, self.selectable.contains(remembered) { return remembered }
        return self.selectable.first
    }
}

/// Limits are caps; only the native text nodes' measured heights contribute to the row.
public enum AstroChatListRowSizing {
    public static let expandedLineLimit = 3

    public static func previewLines(singleLine: Bool, expanded: Bool, nativeAllowsSecondLine: Bool) -> Int {
        if singleLine { return 1 }
        if expanded { return expandedLineLimit }
        return nativeAllowsSecondLine ? 2 : 1
    }

    /// Keep a group's sender or a colored draft marker without consuming a second line.
    /// Appending attributed runs retains spoilers, custom emoji, and the sender's styling.
    public static func inlinePreview(author: NSAttributedString, preview: NSAttributedString?) -> NSAttributedString {
        guard author.length > 0 else { return preview ?? author }
        guard let preview, preview.length > 0 else { return author }
        let result = NSMutableAttributedString(attributedString: author)
        result.append(NSAttributedString(string: ": ", attributes: author.attributes(at: author.length - 1, effectiveRange: nil)))
        result.append(preview)
        return result
    }

    public static func needsDateFooter(titleLineCount: Int, measuredTitleWidth: CGFloat, widthBesideDate: CGFloat) -> Bool {
        return titleLineCount > 1 || measuredTitleWidth > widthBesideDate
    }

    public static func bodyHeight(contentBottom: CGFloat, avatarDiameter: CGFloat, verticalPadding: CGFloat, accessoriesMinHeight: CGFloat) -> CGFloat {
        return ceil(max(44.0, contentBottom + verticalPadding, avatarDiameter + 2.0 * verticalPadding, accessoriesMinHeight))
    }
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
    public static let didChange = Notification.Name("KyoGram.chatListPreferencesDidChange")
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
