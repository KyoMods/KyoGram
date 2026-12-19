import Foundation

/// A bounded, account-local ledger of UTC day buckets. No message or chat
/// identifiers, content, timestamps within a day, or message counts are saved.
public struct AstroLocalSendDays: Codable, Equatable {
    public struct Summary: Equatable {
        public let activeDays: Int
        public let currentStreak: Int
        public let longestStreak: Int
    }

    public static let windowDays = 30

    private enum CodingKeys: String, CodingKey {
        case days
    }

    private var days: [Int32]

    public init() {
        self.days = []
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self).decode([Int32].self, forKey: .days)
        guard values.count <= Self.windowDays, values.allSatisfy({ (0 ..< 3_000_000).contains($0) }),
              zip(values, values.dropFirst()).allSatisfy({ $0.0 < $0.1 }),
              values.isEmpty || values[values.count - 1] - values[0] < Int32(Self.windowDays) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid local day ledger"))
        }
        self.days = values
    }

    private static func utcDay(_ date: Date) -> Int32? {
        let day = (date.timeIntervalSince1970 / 86_400).rounded(.down)
        guard day >= 0, day < 3_000_000 else { return nil }
        return Int32(day)
    }

    /// Use the original acknowledgment's date so replays don't create a new day.
    /// Allow out-of-order deliveries only within the bounded current ledger.
    public mutating func recordDelivery(on date: Date) {
        guard let day = Self.utcDay(date), !self.days.contains(day) else { return }
        let first = max(day, self.days.last ?? day) - Int32(Self.windowDays - 1)
        guard day >= first else { return }
        self.days = (self.days.filter { $0 >= first } + [day]).sorted()
    }

    public func summary(on date: Date) -> Summary {
        guard let today = Self.utcDay(date) else {
            return Summary(activeDays: 0, currentStreak: 0, longestStreak: 0)
        }

        let first = today - Int32(Self.windowDays - 1)
        let active = self.days.filter { $0 >= first && $0 <= today }
        var previous: Int32?
        var streak = 0
        var longest = 0
        for day in active {
            streak = previous == day - 1 ? streak + 1 : 1
            longest = max(longest, streak)
            previous = day
        }

        // Yesterday's streak remains current until the user misses today.
        let current = previous == today || previous == today - 1 ? streak : 0
        return Summary(activeDays: active.count, currentStreak: current, longestStreak: longest)
    }
}
