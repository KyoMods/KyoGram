import Foundation

public struct KyoAutoReplyDay: Codable, Equatable, Comparable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(date: Date, calendar: Calendar = .autoupdatingCurrent) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        self.year = components.year ?? 0
        self.month = components.month ?? 0
        self.day = components.day ?? 0
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }
}

public struct KyoAutoReplyReservation: Equatable {
    public let peerId: Int64
    public let text: String
    public let previousDay: KyoAutoReplyDay?
    public let reservedDay: KyoAutoReplyDay

    public init(peerId: Int64, text: String, previousDay: KyoAutoReplyDay?, reservedDay: KyoAutoReplyDay) {
        self.peerId = peerId
        self.text = text
        self.previousDay = previousDay
        self.reservedDay = reservedDay
    }
}

/// Local, per-account daily auto-responder settings and reply log.
/// Sends at most once per private peer per local calendar day (so 23:59 -> 00:00 resets).
public final class KyoAutoReplyStore {
    public static let shared = KyoAutoReplyStore()
    public static let changed = Notification.Name("KyoGram.autoReplyChanged")
    public static let characterLimit = 1_024
    public static let peerHistoryLimit = 2_048
    public static let maxMessageAge: TimeInterval = 300.0
    public static let maxFutureSkew: TimeInterval = 30.0

    private let defaults: UserDefaults
    private let directory: URL?
    private let lock = NSLock()
    private var signedOut = Set<Int64>()

    public init(
        defaults: UserDefaults = .standard,
        directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("KyoAutoReply", isDirectory: true)
    ) {
        self.defaults = defaults
        self.directory = directory
    }

    private func enabledKey(_ accountId: Int64) -> String { "KyoGram.autoReply.enabled.\(accountId)" }
    private func enabledAtKey(_ accountId: Int64) -> String { "KyoGram.autoReply.enabledAt.\(accountId)" }
    private func textKey(_ accountId: Int64) -> String { "KyoGram.autoReply.text.\(accountId)" }

    public func isEnabled(accountId: Int64) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard !self.signedOut.contains(accountId) else { return false }
        return self.defaults.bool(forKey: self.enabledKey(accountId))
    }

    public func setEnabled(_ enabled: Bool, accountId: Int64, now: Date = Date()) {
        self.lock.lock()
        if self.signedOut.contains(accountId) {
            self.lock.unlock()
            return
        }
        let wasEnabled = self.defaults.bool(forKey: self.enabledKey(accountId))
        if enabled {
            self.defaults.set(true, forKey: self.enabledKey(accountId))
            if !wasEnabled || self.defaults.object(forKey: self.enabledAtKey(accountId)) == nil {
                self.defaults.set(now.timeIntervalSince1970, forKey: self.enabledAtKey(accountId))
            }
        } else {
            self.defaults.removeObject(forKey: self.enabledKey(accountId))
            self.defaults.removeObject(forKey: self.enabledAtKey(accountId))
        }
        self.lock.unlock()
        self.notify(accountId)
    }

    public func replyText(accountId: Int64) -> String {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard !self.signedOut.contains(accountId) else { return "" }
        return self.defaults.string(forKey: self.textKey(accountId)) ?? ""
    }

    @discardableResult
    public func setReplyText(_ rawText: String, accountId: Int64) -> Bool {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= Self.characterLimit else { return false }
        self.lock.lock()
        if self.signedOut.contains(accountId) {
            self.lock.unlock()
            return false
        }
        if trimmed.isEmpty {
            self.defaults.removeObject(forKey: self.textKey(accountId))
        } else {
            self.defaults.set(trimmed, forKey: self.textKey(accountId))
        }
        self.lock.unlock()
        self.notify(accountId)
        return true
    }

    public func repliedPeerCount(accountId: Int64) -> Int {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard !self.signedOut.contains(accountId) else { return 0 }
        return self.readHistory(accountId).count
    }

    public func tryReserveReply(
        accountId: Int64,
        peerId: Int64,
        messageTimestamp: TimeInterval,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> KyoAutoReplyReservation? {
        guard peerId != 0 else { return nil }
        self.lock.lock()
        defer { self.lock.unlock() }

        guard !self.signedOut.contains(accountId),
              self.defaults.bool(forKey: self.enabledKey(accountId)) else {
            return nil
        }
        let text = (self.defaults.string(forKey: self.textKey(accountId)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let nowTime = now.timeIntervalSince1970
        let enabledAt = self.defaults.object(forKey: self.enabledAtKey(accountId)) as? TimeInterval ?? nowTime
        // Reject messages sent before the user enabled auto-reply, old backlog sync, or bogus far-future timestamps.
        guard messageTimestamp >= enabledAt - 2.0,
              nowTime - messageTimestamp <= Self.maxMessageAge,
              messageTimestamp <= nowTime + Self.maxFutureSkew else {
            return nil
        }

        let today = KyoAutoReplyDay(date: Date(timeIntervalSince1970: messageTimestamp), calendar: calendar)
        var history = self.readHistory(accountId)
        let previousDay = history[peerId]
        if let previousDay, previousDay >= today {
            return nil
        }
        history[peerId] = today
        if history.count > Self.peerHistoryLimit {
            let overflow = history.count - Self.peerHistoryLimit
            let keysToDrop = history.sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value < rhs.value }
                return lhs.key < rhs.key
            }.prefix(overflow).map(\.key)
            for key in keysToDrop {
                history.removeValue(forKey: key)
            }
        }
        guard self.writeHistory(history, accountId: accountId) else {
            return nil
        }
        return KyoAutoReplyReservation(peerId: peerId, text: text, previousDay: previousDay, reservedDay: today)
    }

    public func rollbackReservation(_ reservation: KyoAutoReplyReservation, accountId: Int64) {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard !self.signedOut.contains(accountId) else { return }
        var history = self.readHistory(accountId)
        // Only undo if no newer day replaced this reservation.
        guard history[reservation.peerId] == reservation.reservedDay else { return }
        if let previousDay = reservation.previousDay {
            history[reservation.peerId] = previousDay
        } else {
            history.removeValue(forKey: reservation.peerId)
        }
        _ = self.writeHistory(history, accountId: accountId)
    }

    @discardableResult
    public func clearHistory(accountId: Int64) -> Bool {
        self.lock.lock()
        guard !self.signedOut.contains(accountId) else {
            self.lock.unlock()
            return false
        }
        let result = self.writeHistory([:], accountId: accountId)
        self.lock.unlock()
        if result { self.notify(accountId) }
        return result
    }

    public func clear(accountId: Int64, removeSettings: Bool = false, logout: Bool = false) {
        self.lock.lock()
        if logout {
            self.signedOut.insert(accountId)
        }
        if removeSettings {
            self.defaults.removeObject(forKey: self.enabledKey(accountId))
            self.defaults.removeObject(forKey: self.enabledAtKey(accountId))
            self.defaults.removeObject(forKey: self.textKey(accountId))
        }
        _ = self.writeHistory([:], accountId: accountId)
        self.lock.unlock()
        self.notify(accountId)
    }

    private func notify(_ accountId: Int64) {
        NotificationCenter.default.post(name: Self.changed, object: nil, userInfo: ["accountId": accountId])
    }

    private func fileURL(_ accountId: Int64) -> URL? {
        return self.directory?.appendingPathComponent("\(accountId).json")
    }

    private func readHistory(_ accountId: Int64) -> [Int64: KyoAutoReplyDay] {
        guard let url = self.fileURL(accountId),
              let data = try? Data(contentsOf: url),
              data.count <= 512_000,
              let decoded = try? JSONDecoder().decode([String: KyoAutoReplyDay].self, from: data) else {
            return [:]
        }
        var result: [Int64: KyoAutoReplyDay] = [:]
        result.reserveCapacity(decoded.count)
        for (rawKey, day) in decoded {
            if let peerId = Int64(rawKey), peerId != 0, day.year > 0, (1...12).contains(day.month), (1...31).contains(day.day) {
                result[peerId] = day
            }
        }
        return result
    }

    private func writeHistory(_ history: [Int64: KyoAutoReplyDay], accountId: Int64) -> Bool {
        guard let directory = self.directory, let url = self.fileURL(accountId) else { return false }
        do {
            if history.isEmpty {
                if FileManager.default.fileExists(atPath: url.path) {
                    try FileManager.default.removeItem(at: url)
                }
                return true
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoded = Dictionary(uniqueKeysWithValues: history.map { (String($0.key), $0.value) })
            let data = try JSONEncoder().encode(encoded)
            #if os(iOS)
            var noBackupDirectory = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try noBackupDirectory.setResourceValues(values)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: url, options: [.atomic])
            #endif
            return true
        } catch {
            return false
        }
    }
}
