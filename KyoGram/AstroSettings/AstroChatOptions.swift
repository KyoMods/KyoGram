import Foundation

public enum AstroChatOption: Int, CaseIterable {
    case fadeDeletedHistory = 522
    case repeatTextInComposer = 525
    case confirmStickers = 526
    case confirmGIFs = 527
    case hideGreetingSticker = 528
    case hideSponsoredMessages = 529
    case doubleTapToEditOwnText = 531
    case hideReactionChips = 532
    case hideRecordingButton = 533
    case hideSendAsButton = 534
    case wideChannelPosts = 535
    case hideSubscriberChannelButton = 536
    case disableNextChannel = 537
    case disableNextTopic = 538
    case timestampSeconds = 539
    case hideStickerTimes = 542
    case defaultEmojiTab = 543
    case unicodeEmojiFirst = 544
    case exactViewCounts = 545
    case pollResultPreview = 634
}

public enum AstroMessageMenuOption: Int, CaseIterable {
    case hideReply = 641
    case hidePins = 642
    case hideReport = 643
    case hideAuthorBlock = 644
    case hideSaveToFiles = 645
    case hideThread = 646
    case showLimitedJSON = 647
}

public enum AstroMessageSwipeChoice: Int, CaseIterable {
    case reply = 1360
    case off = 1361
    case select = 1362
    case menu = 1363
    case reaction = 1364
}

public enum AstroStickerSize: Int, CaseIterable {
    case compact = 5411
    case regular = 5412
    case large = 5413

    public var scale: Double {
        switch self {
        case .compact: return 0.75
        case .regular: return 1.0
        case .large: return 1.15
        }
    }
}

public enum AstroSavedForwardOptions: Int, CaseIterable {
    case keepNamesAndCaptions = 1
    case hideNames = 2
    case hideNamesAndCaptions = 3

    public init(hideNames: Bool, hideCaptions: Bool) {
        self = hideCaptions ? .hideNamesAndCaptions : (hideNames ? .hideNames : .keepNamesAndCaptions)
    }

    /// The caller applies this only to a draft. Unsupported options fall back to Telegram's normal defaults.
    public func resolved(canHideNames: Bool, canHideCaptions: Bool, defaultHideNames: Bool) -> (hideNames: Bool, hideCaptions: Bool) {
        guard canHideNames else { return (defaultHideNames, false) }
        return (self != .keepNamesAndCaptions, canHideCaptions && self == .hideNamesAndCaptions)
    }
}

/// Applies the local choice at the history renderer, after any queued deliveries.
public struct AstroSponsoredCardPresentation {
    private var wasHidden: Bool?

    public init() {
    }

    public mutating func resolve<Card>(hidden: Bool, interval: Int32?, cards: [Card], previousRevision: Int)
        -> (interval: Int32?, cards: [Card], revision: Int) {
        let changed = self.wasHidden.map { $0 != hidden } ?? false
        self.wasHidden = hidden
        return (hidden ? nil : interval, hidden ? [] : cards, changed ? previousRevision &+ 1 : previousRevision)
    }
}

/// Device-local presentation preferences, scoped to the currently selected Telegram account.
public struct AstroChatOptions {
    public static let optionDidChange = Notification.Name("KyoGram.ChatOptions.didChange")

    public static func changed(_ option: AstroChatOption, accountId: Int64, in notification: Notification) -> Bool {
        notification.name == optionDidChange && notification.userInfo?["accountId"] as? Int64 == accountId
            && notification.userInfo?["option"] as? Int == option.rawValue
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ option: AstroChatOption, accountId: Int64) -> String {
        return "AstroGram.ChatOptions.\(accountId).\(option.rawValue)"
    }

    public func contains(_ option: AstroChatOption, accountId: Int64) -> Bool {
        return self.defaults.bool(forKey: self.key(option, accountId: accountId))
    }

    public func set(_ option: AstroChatOption, enabled: Bool, accountId: Int64) {
        let key = self.key(option, accountId: accountId)
        guard defaults.bool(forKey: key) != enabled else { return }
        if enabled {
            self.defaults.set(true, forKey: key)
        } else {
            self.defaults.removeObject(forKey: key)
        }
        NotificationCenter.default.post(name: Self.optionDidChange, object: nil,
            userInfo: ["accountId": accountId, "option": option.rawValue])
    }

    /// Local settings read when existing history rows are measured, not by Telegram's theme stream.
    public struct HistoryRowAppearance: Equatable {
        fileprivate let enabled: Set<AstroChatOption>
        fileprivate let stickerSize: AstroStickerSize
    }

    private static let historyRowFlags: Set<AstroChatOption> = [.hideReactionChips, .hideStickerTimes, .timestampSeconds, .exactViewCounts]

    /// Register before reading the initial snapshot so toggles cannot be lost. The history
    /// diff compares snapshots, and never needs to treat a display change as a message arrival.
    public func observeHistoryRowAppearance(accountId: Int64, includeWideChannelPosts: Bool, update: @escaping (HistoryRowAppearance) -> Void) -> NSObjectProtocol {
        var relevant = Self.historyRowFlags
        if includeWideChannelPosts { relevant.insert(.wideChannelPosts) }
        let flags = relevant
        let publish = {
            update(HistoryRowAppearance(enabled: Set(flags.filter { self.contains($0, accountId: accountId) }), stickerSize: self.stickerSize(accountId: accountId)))
        }
        let observer = NotificationCenter.default.addObserver(forName: Self.optionDidChange, object: nil, queue: .main) { notification in
            guard notification.userInfo?["accountId"] as? Int64 == accountId else { return }
            if let raw = notification.userInfo?["option"] as? Int, let flag = AstroChatOption(rawValue: raw), flags.contains(flag) {
                publish()
            } else if notification.userInfo?["stickerSize"] as? Int != nil {
                publish()
            }
        }
        publish()
        return observer
    }

    /// Width inside a regular broadcast post. The caller has already subtracted safe-area insets.
    /// The stock share/comments control is 30pt wide and sits 8pt beyond the bubble.
    public static func channelPostContentWidth(safeWidth: CGFloat, edgeInset: CGFloat, contentInsets: CGFloat,
        avatarInset: CGFloat, selectionInset: CGFloat, deliveryInset: CGFloat, hasSideControl: Bool) -> CGFloat {
        max(0, floor(safeWidth - 2 * edgeInset - contentInsets - avatarInset - selectionInset
            - deliveryInset - (hasSideControl ? 38 : 0)))
    }

    public func enabledOptions(accountId: Int64) -> Set<AstroChatOption> {
        return Set(AstroChatOption.allCases.filter { self.contains($0, accountId: accountId) })
    }

    public func menuPreference(_ option: AstroMessageMenuOption, accountId: Int64) -> Bool {
        return self.defaults.bool(forKey: "AstroGram.MessageMenu.\(accountId).\(option.rawValue)")
    }

    public func setMenuPreference(_ option: AstroMessageMenuOption, enabled: Bool, accountId: Int64) {
        self.defaults.set(enabled, forKey: "AstroGram.MessageMenu.\(accountId).\(option.rawValue)")
    }

    public func enabledMenuOptions(accountId: Int64) -> Set<AstroMessageMenuOption> {
        return Set(AstroMessageMenuOption.allCases.filter { self.menuPreference($0, accountId: accountId) })
    }

    public func swipeChoice(accountId: Int64) -> AstroMessageSwipeChoice {
        return AstroMessageSwipeChoice(rawValue: self.defaults.integer(forKey: "AstroGram.MessageSwipe.\(accountId)")) ?? .reply
    }

    public func setSwipeChoice(_ value: AstroMessageSwipeChoice, accountId: Int64) {
        self.defaults.set(value.rawValue, forKey: "AstroGram.MessageSwipe.\(accountId)")
    }

    public func savedForwardOptions(accountId: Int64) -> AstroSavedForwardOptions? {
        return AstroSavedForwardOptions(rawValue: self.defaults.integer(forKey: "AstroGram.ForwardOptions.\(accountId)"))
    }

    public func setSavedForwardOptions(_ value: AstroSavedForwardOptions?, accountId: Int64) {
        let key = "AstroGram.ForwardOptions.\(accountId)"
        if let value {
            self.defaults.set(value.rawValue, forKey: key)
        } else {
            self.defaults.removeObject(forKey: key)
        }
    }

    public func stickerSize(accountId: Int64) -> AstroStickerSize {
        let value = self.defaults.integer(forKey: "AstroGram.StickerSize.\(accountId)")
        return AstroStickerSize(rawValue: value) ?? .regular
    }

    public func setStickerSize(_ value: AstroStickerSize, accountId: Int64) {
        guard self.stickerSize(accountId: accountId) != value else { return }
        self.defaults.set(value.rawValue, forKey: "AstroGram.StickerSize.\(accountId)")
        NotificationCenter.default.post(name: Self.optionDidChange, object: nil,
            userInfo: ["accountId": accountId, "stickerSize": value.rawValue])
    }

    public func permitsNextUnreadNavigation(isTopic: Bool, accountId: Int64) -> Bool {
        return !self.contains(isTopic ? .disableNextTopic : .disableNextChannel, accountId: accountId)
    }
}

/// Presentation-only helpers. Callers must still enforce message ownership and content protection.
public enum AstroMessageMenuPreview {
    public static func textJSON(_ text: String) -> String? {
        guard !text.isEmpty else { return nil }
        // Keep the alert readable. Do not serialize a Message, identifiers or timestamps.
        // A single Character can be thousands of combining marks. Limit both the
        // visible character count and the actual text passed to the native alert.
        let byteLimit = text.utf8.index(text.startIndex, offsetBy: 1024, limitedBy: text.endIndex) ?? text.endIndex
        var end = text.startIndex
        for _ in 0..<200 {
            guard end < byteLimit else { break }
            let next = text.index(after: end)
            guard next <= byteLimit else { break }
            end = next
        }
        let sample = String(text[..<end]) + (end == text.endIndex ? "" : "…")
        guard let data = try? JSONSerialization.data(withJSONObject: ["text": sample], options: [.prettyPrinted]) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Unknown counts stay absent; zero is a visible count, not a missing value.
    public static func visiblePollCountLines(_ choices: [(label: String, count: Int32?)]) -> [String] {
        choices.compactMap { choice in
            choice.count.map { "\(choice.label): \($0)" }
        }
    }

    public static func canShowPollCounts(isPublic: Bool, hasVotes: Bool, isClosed: Bool, hiddenUntilClose: Bool, isCreator: Bool, hasVisibleSelectedCount: Bool) -> Bool {
        guard isPublic && hasVotes else { return false }
        return isClosed || (!hiddenUntilClose && (isCreator || hasVisibleSelectedCount))
    }
}
