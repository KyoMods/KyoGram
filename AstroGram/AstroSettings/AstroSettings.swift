import Foundation

public enum AstroStorageModeRequest: String {
    case standalone
    case shared
}

public enum AstroTranslationProvider: String {
    case telegram
    case google
    case system
}

public struct AstroSettings {
    private static let backgroundNotificationsKey = "AstroGram.backgroundNotifications"
    private static let extendedBackgroundKey = "AstroGram.extendedBackgroundNotifications"
    private static let hideTabBarKey = "AstroGram.hideTabBar"
    private static let disableStorySwipeKey = "AstroGram.disableStorySwipe"
    private static let saveObservedActivityKey = "AstroGram.saveObservedActivity"
    private static let saveReadDatesKey = "AstroGram.saveReadDates"
    private static let translationProviderKey = "AstroGram.translationProvider"
    private static let storageModeRequestKey = "AstroGram.storageModeRequest"
    private static let storageMigrationInProgressKey = "AstroGram.storageMigrationInProgress"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var backgroundNotifications: Bool {
        get { self.defaults.object(forKey: Self.backgroundNotificationsKey) as? Bool ?? false }
        nonmutating set { self.defaults.set(newValue, forKey: Self.backgroundNotificationsKey) }
    }

    public var hideTabBar: Bool {
        get { self.defaults.bool(forKey: Self.hideTabBarKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.hideTabBarKey) }
    }

    public var saveObservedActivity: Bool {
        get { self.defaults.object(forKey: Self.saveObservedActivityKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.saveObservedActivityKey) }
    }

    public var saveReadDates: Bool {
        get { self.defaults.object(forKey: Self.saveReadDatesKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.saveReadDatesKey) }
    }

    public var disableStorySwipe: Bool {
        get { self.defaults.bool(forKey: Self.disableStorySwipeKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.disableStorySwipeKey) }
    }

    public var translationProvider: AstroTranslationProvider {
        get { self.defaults.string(forKey: Self.translationProviderKey).flatMap(AstroTranslationProvider.init(rawValue:)) ?? .telegram }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.translationProviderKey) }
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
