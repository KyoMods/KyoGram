import Foundation

/// Local publication preferences for the current Telegram account. These do not
/// affect what can be viewed, the content sent, or settings on other devices.
public struct AstroPrivacySettings {
    public static let publicationDidChange = Notification.Name("AstroGram.privacy.publicationDidChange")

    private let defaults: UserDefaults
    public let accountId: Int64

    public init(accountId: Int64, defaults: UserDefaults = .standard) {
        self.accountId = accountId
        self.defaults = defaults
    }

    private func key(_ option: String) -> String {
        return "AstroGram.privacy.\(self.accountId).\(option)"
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
