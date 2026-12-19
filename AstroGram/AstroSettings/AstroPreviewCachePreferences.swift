import Foundation

public enum AstroPreviewCleanupInterval: Int, CaseIterable {
    case off = 0
    case weekly = 7
    case monthly = 30
}

public enum AstroPreviewCleanupCategory: String, CaseIterable {
    case videoFirstFrames
    case stickerFirstFrames
}

public struct AstroPreviewCachePreferences {
    public static let didChange = Notification.Name("AstroGram.previewCachePreferencesChanged")
    private static let lock = NSLock()
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ suffix: String, _ accountId: Int64) -> String {
        return "AstroGram.previewCleanup.\(accountId).\(suffix)"
    }

    public func interval(accountId: Int64) -> AstroPreviewCleanupInterval {
        return AstroPreviewCleanupInterval(rawValue: self.defaults.integer(forKey: self.key("interval", accountId))) ?? .off
    }

    public func setInterval(_ interval: AstroPreviewCleanupInterval, accountId: Int64, now: Date = Date()) {
        Self.lock.lock()
        self.defaults.set(interval.rawValue, forKey: self.key("interval", accountId))
        self.defaults.set(now, forKey: self.key("lastAttempt", accountId))
        Self.lock.unlock()
        self.notify()
    }

    public func categories(accountId: Int64) -> Set<AstroPreviewCleanupCategory> {
        let raw = self.defaults.stringArray(forKey: self.key("categories", accountId)) ?? []
        return Set(raw.compactMap(AstroPreviewCleanupCategory.init(rawValue:)))
    }

    public func setCategories(_ categories: Set<AstroPreviewCleanupCategory>, accountId: Int64) {
        Self.lock.lock()
        self.defaults.set(categories.map(\.rawValue).sorted(), forKey: self.key("categories", accountId))
        Self.lock.unlock()
        self.notify()
    }

    private func notify() {
        if self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.didChange, object: nil)
        }
    }

    public func claimDueCategories(accountId: Int64, now: Date = Date()) -> Set<AstroPreviewCleanupCategory> {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        let interval = self.interval(accountId: accountId)
        let categories = self.categories(accountId: accountId)
        let attemptKey = self.key("lastAttempt", accountId)
        guard interval != .off, !categories.isEmpty else { return [] }
        guard let lastAttempt = self.defaults.object(forKey: attemptKey) as? Date else {
            self.defaults.set(now, forKey: attemptKey)
            return []
        }
        guard now.timeIntervalSince(lastAttempt) >= Double(interval.rawValue) * 24 * 60 * 60 else { return [] }
        self.defaults.set(now, forKey: attemptKey)
        return categories
    }
}
