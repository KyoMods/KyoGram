import Foundation

public struct AstroSearchWeek {
    public struct Day: Equatable {
        public let date: Date
        public let isToday: Bool
    }

    /// The user's Calendar determines week start and day boundaries, including DST.
    public static func days(containing date: Date, calendar: Calendar = .autoupdatingCurrent) -> [Day] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            return Day(date: day, isToday: calendar.isDate(day, inSameDayAs: date))
        }
    }
}
