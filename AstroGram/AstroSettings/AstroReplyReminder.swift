import Foundation
#if os(iOS)
import UserNotifications
#endif

public struct AstroReplyReminder: Hashable {
    public enum Delay: TimeInterval, CaseIterable {
        case oneHour = 3600
        case threeHours = 10800
        case tomorrow = 86400
    }

    private static let prefix = "AstroGram.replyReminder."
    public let accountId: Int64
    public let peerId: Int64

    public init(accountId: Int64, peerId: Int64) {
        self.accountId = accountId
        self.peerId = peerId
    }

    public static func accountPrefix(_ accountId: Int64) -> String {
        return Self.prefix + String(accountId) + "."
    }

    public var identifier: String {
        return Self.accountPrefix(self.accountId) + String(self.peerId)
    }

    public func requestIdentifier(token: UUID) -> String {
        return self.identifier + "." + token.uuidString
    }

    public func includesRequest(_ requestIdentifier: String) -> Bool {
        return requestIdentifier == self.identifier || requestIdentifier.hasPrefix(self.identifier + ".")
    }

    public static func ownsIdentifier(_ identifier: String) -> Bool {
        guard identifier.hasPrefix(Self.prefix) else { return false }
        let parts = identifier.dropFirst(Self.prefix.count).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2 || parts.count == 3, Int64(parts[0]) != nil, Int64(parts[1]) != nil else { return false }
        return parts.count == 2 || UUID(uuidString: String(parts[2])) != nil
    }
}

/// A reminder's latest explicit action wins even when OS permission and scheduling callbacks finish out of order.
public final class AstroReplyReminderIntents {
    private let lock = NSLock()
    private var current: [AstroReplyReminder: UUID] = [:]
    private var invalidatedAccounts = Set<Int64>()

    public init() {}

    public func replace(_ reminder: AstroReplyReminder) -> UUID? {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard !self.invalidatedAccounts.contains(reminder.accountId) else { return nil }
        let token = UUID()
        self.current[reminder] = token
        return token
    }

    public func accepts(_ reminder: AstroReplyReminder, token: UUID) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return !self.invalidatedAccounts.contains(reminder.accountId) && self.current[reminder] == token
    }

    public func clear(accountId: Int64) {
        self.lock.lock()
        self.invalidatedAccounts.insert(accountId)
        self.current = self.current.filter { $0.key.accountId != accountId }
        self.lock.unlock()
    }
}

#if os(iOS)
public final class AstroReplyReminderScheduler {
    public static let shared = AstroReplyReminderScheduler()

    public enum Result: Equatable {
        case scheduled
        case denied
        case unavailable
    }

    private let intents = AstroReplyReminderIntents()

    /// Only call from an explicit reminder action. It cannot send a Telegram message.
    public func schedule(_ reminder: AstroReplyReminder, delay: AstroReplyReminder.Delay, completion: @escaping (Result) -> Void) {
        let center = UNUserNotificationCenter.current()
        let finish: (Result) -> Void = { result in DispatchQueue.main.async { completion(result) } }
        guard let token = self.intents.replace(reminder) else { finish(.unavailable); return }
        let requestIdentifier = reminder.requestIdentifier(token: token)
        let add: () -> Void = {
            guard self.intents.accepts(reminder, token: token) else { return }
            let content = UNMutableNotificationContent()
            content.title = "AstroGram reminder"
            content.body = "You wanted to reply to a chat."
            content.sound = .default
            content.userInfo = ["accountId": String(reminder.accountId), "peerId": String(reminder.peerId)]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay.rawValue, repeats: false)
            let request = UNNotificationRequest(identifier: requestIdentifier, content: content, trigger: trigger)
            center.add(request) { error in
                guard self.intents.accepts(reminder, token: token) else {
                    center.removePendingNotificationRequests(withIdentifiers: [requestIdentifier])
                    center.removeDeliveredNotifications(withIdentifiers: [requestIdentifier])
                    return
                }
                if error == nil {
                    self.cleanup(reminder, token: token, keeping: requestIdentifier)
                }
                finish(error == nil ? .scheduled : .unavailable)
            }
        }

        center.getNotificationSettings { settings in
            guard self.intents.accepts(reminder, token: token) else { return }
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                add()
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound]) { granted, error in
                    guard self.intents.accepts(reminder, token: token) else { return }
                    if granted {
                        add()
                    } else {
                        finish(error == nil ? .denied : .unavailable)
                    }
                }
            case .denied:
                finish(.denied)
            @unknown default:
                finish(.unavailable)
            }
        }
    }

    public func cancel(_ reminder: AstroReplyReminder) {
        guard let token = self.intents.replace(reminder) else { return }
        self.cleanup(reminder, token: token, keeping: nil)
    }

    private func cleanup(_ reminder: AstroReplyReminder, token: UUID, keeping: String?) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            guard self.intents.accepts(reminder, token: token) else { return }
            let old = requests.map(\.identifier).filter { reminder.includesRequest($0) && $0 != keeping }
            center.removePendingNotificationRequests(withIdentifiers: old)
        }
        center.getDeliveredNotifications { notifications in
            guard self.intents.accepts(reminder, token: token) else { return }
            let old = notifications.map { $0.request.identifier }.filter { reminder.includesRequest($0) && $0 != keeping }
            center.removeDeliveredNotifications(withIdentifiers: old)
        }
    }

    public func clear(accountId: Int64) {
        self.intents.clear(accountId: accountId)
        let center = UNUserNotificationCenter.current()
        let prefix = AstroReplyReminder.accountPrefix(accountId)
        center.getPendingNotificationRequests { requests in
            center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier).filter { $0.hasPrefix(prefix) })
        }
        center.getDeliveredNotifications { notifications in
            center.removeDeliveredNotifications(withIdentifiers: notifications.map { $0.request.identifier }.filter { $0.hasPrefix(prefix) })
        }
    }
}
#endif
