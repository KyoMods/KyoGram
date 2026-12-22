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
    public static func isRecentOnlineObservation(activityTimestamp: Int32, now: Int32) -> Bool {
        let elapsed = Int64(now) - Int64(activityTimestamp)
        return elapsed >= 0 && elapsed <= 30
    }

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

    /// A restored or programmatically selected non-Chats root has no Back button or Chats shortcut.
    /// Keep a route to Chats there without clearing the user's hidden-dock preference.
    public func rootDockHiddenOverride(isChatsSelected: Bool) -> Bool? {
        return self.hideTabBar ? isChatsSelected : nil
    }

    /// Search, selection and folder reordering own their toolbar until their exit transition.
    /// A returning chat-list screen must not replace that state with the idle dock preference.
    public func chatDockHiddenOnAppearance(isSearching: Bool, isEditing: Bool, isReordering: Bool) -> Bool? {
        guard !isSearching, !isEditing, !isReordering else { return nil }
        return self.hideTabBar
    }

    public var saveObservedActivity: Bool {
        get { self.defaults.object(forKey: Self.saveObservedActivityKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.saveObservedActivityKey) }
    }

    public var saveReadDates: Bool {
        get { self.defaults.object(forKey: Self.saveReadDatesKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.saveReadDatesKey) }
    }

    public func saveObservedActivity(accountId: Int64) -> Bool {
        return self.defaults.object(forKey: "\(Self.saveObservedActivityKey).\(accountId)") as? Bool ?? self.saveObservedActivity
    }

    public func setSaveObservedActivity(_ value: Bool, accountId: Int64) {
        self.defaults.set(value, forKey: "\(Self.saveObservedActivityKey).\(accountId)")
    }

    public func saveReadDates(accountId: Int64) -> Bool {
        return self.defaults.object(forKey: "\(Self.saveReadDatesKey).\(accountId)") as? Bool ?? self.saveReadDates
    }

    public func setSaveReadDates(_ value: Bool, accountId: Int64) {
        self.defaults.set(value, forKey: "\(Self.saveReadDatesKey).\(accountId)")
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

    public var classicSettingsAppearance: Bool {
        get { return self.defaults.bool(forKey: "AstroGram.classicSettingsAppearance") }
        nonmutating set { self.defaults.set(newValue, forKey: "AstroGram.classicSettingsAppearance") }
    }

    public var showStoryRepostAction: Bool {
        get { return self.defaults.object(forKey: "AstroGram.showStoryRepostAction") as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: "AstroGram.showStoryRepostAction") }
    }

    public func synchronize() -> Bool {
        return self.defaults.synchronize()
    }
}
