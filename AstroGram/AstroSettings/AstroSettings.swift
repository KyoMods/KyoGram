import Foundation

public struct AstroSettings {
    private static let faqShortcutKey = "AstroGram.showFAQShortcut"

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
}
