import Foundation

/// Local publication preferences for the current Telegram account. These do not
/// affect what can be viewed, the content sent, or settings on other devices.
public struct KyoPrivacySettings {
    public static let publicationDidChange = Notification.Name("KyoGram.privacy.publicationDidChange")

    private let defaults: UserDefaults
    public let accountId: Int64

    public init(accountId: Int64, defaults: UserDefaults = .standard) {
        self.accountId = accountId
        self.defaults = defaults
    }

    private func key(_ option: String) -> String {
        return "KyoGram.privacy.\(self.accountId).\(option)"
    }

    private func set(_ value: Bool, option: String) {
        guard self.defaults.bool(forKey: self.key(option)) != value else {
            return
        }
        self.defaults.set(value, forKey: self.key(option))
        NotificationCenter.default.post(name: Self.publicationDidChange, object: NSNumber(value: self.accountId))
    }

    public var ghostMode: Bool {
        get { self.defaults.bool(forKey: self.key("ghostMode")) }
        nonmutating set { self.set(newValue, option: "ghostMode") }
    }

    public func hasGhostException(peerId: Int64) -> Bool {
        return self.defaults.bool(forKey: self.key("ghostException.\(peerId)"))
    }

    public func setGhostException(_ value: Bool, peerId: Int64) {
        self.set(value, option: "ghostException.\(peerId)")
    }

    public func ghostModeApplies(peerId: Int64?) -> Bool {
        return self.ghostMode && !(peerId.map { self.hasGhostException(peerId: $0) } ?? false)
    }

    public var suppressTyping: Bool {
        get { self.defaults.bool(forKey: self.key("suppressTyping")) }
        nonmutating set { self.set(newValue, option: "suppressTyping") }
    }

    public var suppressRecording: Bool {
        get { self.defaults.bool(forKey: self.key("suppressRecording")) }
        nonmutating set { self.set(newValue, option: "suppressRecording") }
    }

    public var suppressUploading: Bool {
        get { self.defaults.bool(forKey: self.key("suppressUploading")) }
        nonmutating set { self.set(newValue, option: "suppressUploading") }
    }

    public var suppressAutomaticRead: Bool {
        get { self.defaults.bool(forKey: self.key("suppressAutomaticRead")) }
        nonmutating set { self.set(newValue, option: "suppressAutomaticRead") }
    }

    public var privateChatStopWords: [String] {
        return self.defaults.stringArray(forKey: self.key("privateChatStopWords")) ?? []
    }

    public func setPrivateChatStopWords(_ draft: String) {
        let terms = Self.normalizedPrivateChatStopWords(draft)
        self.defaults.set(terms, forKey: self.key("privateChatStopWords"))
    }

    public static func normalizedPrivateChatStopWords(_ draft: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for rawTerm in draft.split(separator: ",") {
            let term = String(rawTerm.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
            let normalized = term.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            if !term.isEmpty && seen.insert(normalized).inserted {
                result.append(term)
            }
            if result.count == 24 {
                break
            }
        }
        return result
    }

    public static func containsPrivateChatStopWord(_ text: String, terms: [String]) -> Bool {
        guard !text.isEmpty else { return false }
        let locale = Locale(identifier: "en_US_POSIX")
        return terms.contains { term in
            return !term.isEmpty && text.range(of: term, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: locale) != nil
        }
    }

    public var requireWebWarnings: Bool {
        get { self.defaults.bool(forKey: self.key("requireWebWarnings")) }
        nonmutating set { self.set(newValue, option: "requireWebWarnings") }
    }

    public func warnsAboutWebTransport(scheme: String?) -> Bool {
        return self.requireWebWarnings && scheme?.lowercased() == "http"
    }

    public var hidePhoneInSettings: Bool {
        get { self.defaults.bool(forKey: self.key("hidePhoneInSettings")) }
        nonmutating set { self.set(newValue, option: "hidePhoneInSettings") }
    }

    public var markPrivateChatReadAfterReply: Bool {
        get { self.defaults.bool(forKey: self.key("markPrivateChatReadAfterReply")) }
        nonmutating set { self.set(newValue, option: "markPrivateChatReadAfterReply") }
    }

    public var confirmManualRead: Bool {
        get { self.defaults.bool(forKey: self.key("confirmManualRead")) }
        nonmutating set { self.set(newValue, option: "confirmManualRead") }
    }

    public enum SilentSend: String {
        case never
        case ghostOnly
        case always
    }

    public var silentSend: SilentSend {
        get { self.defaults.string(forKey: self.key("silentSend")).flatMap(SilentSend.init(rawValue:)) ?? .never }
        nonmutating set {
            guard self.silentSend != newValue else { return }
            self.defaults.set(newValue.rawValue, forKey: self.key("silentSend"))
            NotificationCenter.default.post(name: Self.publicationDidChange, object: NSNumber(value: self.accountId))
        }
    }

    public var defaultsToSilentSending: Bool {
        return self.defaultsToSilentSending(peerId: nil)
    }

    public func defaultsToSilentSending(peerId: Int64?) -> Bool {
        return self.silentSend == .always || (self.silentSend == .ghostOnly && self.ghostModeApplies(peerId: peerId))
    }

    public var automaticallyReadsPrivateChats: Bool {
        return self.automaticallyReadsPrivateChat(peerId: nil)
    }

    public func automaticallyReadsPrivateChat(peerId: Int64?) -> Bool {
        return !self.ghostModeApplies(peerId: peerId) && !self.suppressAutomaticRead
    }

    public enum ActivityKind {
        case typing
        case recording
        case uploading
    }

    public func publishes(_ kind: ActivityKind, peerId: Int64? = nil) -> Bool {
        guard !self.ghostModeApplies(peerId: peerId) else {
            return false
        }
        switch kind {
        case .typing:
            return !self.suppressTyping
        case .recording:
            return !self.suppressRecording
        case .uploading:
            return !self.suppressUploading
        }
    }

}

/// Device-local display cursor. Message ids in a private chat are not consecutive;
/// only count actual incoming records, and keep unaccounted unread messages if history has holes.
public struct KyoLocalReadMark: Codable, Equatable {
    public let throughId: Int32

    public init(throughId: Int32) {
        self.throughId = throughId
    }

    public func remainingCount(serverRead: Int32, serverCount: Int32, topId: Int32,
                               incoming: (ClosedRange<Int32>) -> (count: Int, hasHoles: Bool)) -> Int32 {
        guard serverCount > 0, self.throughId > serverRead else { return serverCount }
        guard topId > self.throughId else { return 0 }
        let tail = incoming((self.throughId + 1)...topId)
        let knownUnread = min(serverCount, Int32(clamping: tail.count))
        guard tail.hasHoles else { return knownUnread }
        let viewed = incoming((serverRead + 1)...self.throughId)
        return max(knownUnread, serverCount - min(serverCount, Int32(clamping: viewed.count)))
    }
}
