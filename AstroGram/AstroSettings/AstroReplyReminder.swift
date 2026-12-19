import Foundation
#if os(iOS)
import UserNotifications
#endif

public struct AstroReplyReminder: Equatable {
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

    public static func ownsIdentifier(_ identifier: String) -> Bool {
        guard identifier.hasPrefix(Self.prefix) else { return false }
        let parts = identifier.dropFirst(Self.prefix.count).split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 2 && parts.allSatisfy { Int64($0) != nil }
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

    private let lock = NSLock()
    private var invalidatedAccounts = Set<Int64>()

    private func accepts(accountId: Int64) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return !self.invalidatedAccounts.contains(accountId)
    }

    /// Only call from an explicit reminder action. It cannot send a Telegram message.
    public func schedule(_ reminder: AstroReplyReminder, delay: AstroReplyReminder.Delay, completion: @escaping (Result) -> Void) {
        let center = UNUserNotificationCenter.current()
        let finish: (Result) -> Void = { result in DispatchQueue.main.async { completion(result) } }
        let add: () -> Void = {
            guard self.accepts(accountId: reminder.accountId) else { finish(.unavailable); return }
            let content = UNMutableNotificationContent()
            content.title = "AstroGram reminder"
            content.body = "You wanted to reply to a chat."
            content.sound = .default
            content.userInfo = ["accountId": String(reminder.accountId), "peerId": String(reminder.peerId)]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay.rawValue, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
            center.add(request) { error in
                guard self.accepts(accountId: reminder.accountId) else {
                    self.cancel(reminder)
                    finish(.unavailable)
                    return
                }
                finish(error == nil ? .scheduled : .unavailable)
            }
        }

        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                add()
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound]) { granted, error in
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
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [reminder.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [reminder.identifier])
    }

    public func clear(accountId: Int64) {
        self.lock.lock()
        self.invalidatedAccounts.insert(accountId)
        self.lock.unlock()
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
