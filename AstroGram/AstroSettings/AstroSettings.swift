import Foundation

public enum AstroStorageModeRequest: String {
    case standalone
    case shared
}

public struct AstroSettings {
    private static let faqShortcutKey = "AstroGram.showFAQShortcut"
    private static let backgroundNotificationsKey = "AstroGram.backgroundNotifications"
    private static let extendedBackgroundKey = "AstroGram.extendedBackgroundNotifications"
    private static let storageModeRequestKey = "AstroGram.storageModeRequest"
    private static let storageMigrationInProgressKey = "AstroGram.storageMigrationInProgress"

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

    public var extendedBackgroundNotifications: Bool {
        get { self.defaults.object(forKey: Self.extendedBackgroundKey) as? Bool ?? false }
        nonmutating set { self.defaults.set(newValue, forKey: Self.extendedBackgroundKey) }
    }

    public var storageModeRequest: AstroStorageModeRequest? {
        get { self.defaults.string(forKey: Self.storageModeRequestKey).flatMap(AstroStorageModeRequest.init(rawValue:)) }
        nonmutating set { self.defaults.set(newValue?.rawValue, forKey: Self.storageModeRequestKey) }
    }

    public var storageMigrationInProgress: Bool {
        get { self.defaults.bool(forKey: Self.storageMigrationInProgressKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.storageMigrationInProgressKey) }
    }

    public func synchronize() -> Bool {
        return self.defaults.synchronize()
    }
}
