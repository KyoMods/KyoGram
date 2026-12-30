import Foundation

public final class KyoBotNoticePreferences {
    public static let shared = KyoBotNoticePreferences()

    private struct Key: Hashable {
        let accountId: Int64
        let botId: Int64
    }

    private let defaults: UserDefaults
    private let lock = NSLock()
    private var shown = Set<Key>()
    private var shownOrder: [Key] = []

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func preferenceKey(_ accountId: Int64) -> String {
        return "KyoGram.botSafetyNotice.\(accountId)"
    }

    public func isEnabled(accountId: Int64) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.defaults.bool(forKey: self.preferenceKey(accountId))
    }

    public func setEnabled(_ enabled: Bool, accountId: Int64) {
        self.lock.lock()
        defer { self.lock.unlock() }
        self.defaults.set(enabled, forKey: self.preferenceKey(accountId))
        if !enabled {
            self.shown = self.shown.filter { $0.accountId != accountId }
            self.shownOrder.removeAll { $0.accountId == accountId }
        }
    }

    public func markShownIfNeeded(accountId: Int64, botId: Int64) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard self.defaults.bool(forKey: self.preferenceKey(accountId)) else { return false }
        let key = Key(accountId: accountId, botId: botId)
        guard !self.shown.contains(key) else { return false }
        if self.shownOrder.count >= 4096 {
            let evicted = self.shownOrder.removeFirst()
            self.shown.remove(evicted)
        }
        self.shown.insert(key)
        self.shownOrder.append(key)
        return true
    }
}
