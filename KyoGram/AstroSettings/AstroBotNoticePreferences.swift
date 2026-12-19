import Foundation

public final class AstroBotNoticePreferences {
    public static let shared = AstroBotNoticePreferences()

    private struct Key: Hashable {
        let accountId: Int64
        let botId: Int64
    }

    private let defaults: UserDefaults
    private let lock = NSLock()
    private var shown = Set<Key>()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func preferenceKey(_ accountId: Int64) -> String {
        return "AstroGram.botSafetyNotice.\(accountId)"
    }

    public func isEnabled(accountId: Int64) -> Bool {
        return self.defaults.bool(forKey: self.preferenceKey(accountId))
    }

    public func setEnabled(_ enabled: Bool, accountId: Int64) {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.defaults.set(enabled, forKey: self.preferenceKey(accountId))
        if !enabled {
            self.shown = self.shown.filter { $0.accountId != accountId }
        }
    }

    public func markShownIfNeeded(accountId: Int64, botId: Int64) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard self.isEnabled(accountId: accountId) else { return false }
        let key = Key(accountId: accountId, botId: botId)
        if self.shown.count >= 4096 && !self.shown.contains(key) {
            self.shown.removeAll(keepingCapacity: true)
        }
        return self.shown.insert(key).inserted
    }
}
