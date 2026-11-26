import Foundation

public struct AstroSettings {
    private static let faqShortcutKey = "AstroGram.showFAQShortcut"
    private static let backgroundNotificationsKey = "AstroGram.backgroundNotifications"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var showFAQShortcut: Bool {
        get {
            self.defaults.object(forKey: Self.faqShortcutKey) as? Bool ?? false
        }
        nonmutating set {
            self.defaults.set(newValue, forKey: Self.faqShortcutKey)
        }
    }

    public var backgroundNotifications: Bool {
        get { self.defaults.object(forKey: Self.backgroundNotificationsKey) as? Bool ?? false }
        nonmutating set { self.defaults.set(newValue, forKey: Self.backgroundNotificationsKey) }
    }
}
