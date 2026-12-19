import AstroSettings
import Foundation
import XCTest

final class AstroSearchWeekTests: XCTestCase {
    func testWidgetIsOptInAndCanBeTurnedOff() throws {
        let suite = "AstroSearchWeekTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroChatListPreferences(defaults: defaults)
        XCTAssertFalse(preferences[.searchClockAndWeek])
        preferences[.searchClockAndWeek] = true
        XCTAssertTrue(AstroChatListPreferences(defaults: defaults)[.searchClockAndWeek])
        preferences[.searchClockAndWeek] = false
        XCTAssertFalse(preferences[.searchClockAndWeek])
    }

    func testWeekUsesCalendarFirstDayRatherThanHardcodedMonday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 21)))
        calendar.firstWeekday = 1
        let sunday = AstroSearchWeek.days(containing: date, calendar: calendar)
        calendar.firstWeekday = 2
        let monday = AstroSearchWeek.days(containing: date, calendar: calendar)
        XCTAssertEqual(sunday.count, 7)
        XCTAssertEqual(monday.count, 7)
        XCTAssertEqual(sunday.first.map { calendar.component(.day, from: $0.date) }, 13)
        XCTAssertEqual(monday.first.map { calendar.component(.day, from: $0.date) }, 14)
        XCTAssertEqual(sunday.filter(\.isToday).count, 1)
        XCTAssertEqual(monday.filter(\.isToday).count, 1)
    }

    func testWeekCrossesDaylightTransitionWithCalendarDayBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        calendar.firstWeekday = 1
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 18)))
        let week = AstroSearchWeek.days(containing: date, calendar: calendar)
        XCTAssertEqual(week.map { calendar.component(.day, from: $0.date) }, Array(8...14))
        XCTAssertEqual(week.map { calendar.component(.hour, from: $0.date) }, Array(repeating: 0, count: 7))
        XCTAssertEqual(week[1].date.timeIntervalSince(week[0].date), 23 * 60 * 60)
        XCTAssertEqual(week.filter(\.isToday).count, 1)
    }
}
