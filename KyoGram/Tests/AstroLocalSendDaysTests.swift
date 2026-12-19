import Foundation
import XCTest
import AstroSettings

final class AstroLocalSendDaysTests: XCTestCase {
    private func day(_ offset: Int, seconds: TimeInterval = 0) -> Date {
        return Date(timeIntervalSince1970: TimeInterval((20_000 + offset) * 86_400) + seconds)
    }

    func testSameDayReplayIsIdempotentAndNewDayStartsAtUTCMidnight() {
        var days = AstroLocalSendDays()
        days.recordDelivery(on: self.day(0))
        let first = days
        days.recordDelivery(on: self.day(0, seconds: 86_399.99))
        XCTAssertEqual(first, days)
        days.recordDelivery(on: self.day(1))
        let summary = days.summary(on: self.day(1))
        XCTAssertEqual(summary.activeDays, 2)
        XCTAssertEqual(summary.currentStreak, 2)
        days.recordDelivery(on: self.day(0))
        XCTAssertEqual(days.summary(on: self.day(1)), summary)
    }

    func testConsecutiveDaysAcrossDaylightSavingShiftUseUTC() throws {
        let parse = ISO8601DateFormatter()
        let first = try XCTUnwrap(parse.date(from: "2025-03-08T23:55:00-05:00"))
        let second = try XCTUnwrap(parse.date(from: "2025-03-09T23:55:00-04:00"))
        XCTAssertEqual(second.timeIntervalSince(first), 23 * 3_600)
        var days = AstroLocalSendDays()
        days.recordDelivery(on: first)
        days.recordDelivery(on: second)
        XCTAssertEqual(days.summary(on: second).currentStreak, 2)
    }

    func testMissedDayResetsCurrentButNotLongestAndYesterdayRemainsCurrent() {
        var days = AstroLocalSendDays()
        for day in [0, 1, 2, 4] {
            days.recordDelivery(on: self.day(day))
        }
        let yesterday = days.summary(on: self.day(5))
        XCTAssertEqual(yesterday.activeDays, 4)
        XCTAssertEqual(yesterday.currentStreak, 1)
        XCTAssertEqual(yesterday.longestStreak, 3)
        XCTAssertEqual(days.summary(on: self.day(6)).currentStreak, 0)
    }

    func testWindowIncludesTodayAndPreviousTwentyNineDays() throws {
        var days = AstroLocalSendDays()
        for day in 0 ..< 50 {
            days.recordDelivery(on: self.day(day))
        }
        let latest = days.summary(on: self.day(49))
        XCTAssertEqual(latest.activeDays, 30)
        XCTAssertEqual(latest.longestStreak, 30)
        XCTAssertEqual(latest.currentStreak, 30)
        XCTAssertEqual(days.summary(on: self.day(50)).activeDays, 29)
        XCTAssertEqual(days.summary(on: self.day(79)).activeDays, 0)

        days.recordDelivery(on: self.day(19))
        let encoded = try JSONEncoder().encode(days)
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: [Int]])
        XCTAssertEqual(saved, ["days": Array(20_020 ... 20_049)])
        XCTAssertEqual(try JSONDecoder().decode(AstroLocalSendDays.self, from: encoded), days)
    }

    func testLateConfirmationPreservesOriginalDayAndSummaryNeverShowsFutureDay() {
        var days = AstroLocalSendDays()
        days.recordDelivery(on: self.day(5))
        days.recordDelivery(on: self.day(4))
        XCTAssertEqual(days.summary(on: self.day(2)).activeDays, 0)
        XCTAssertEqual(days.summary(on: self.day(4)).activeDays, 1)
        XCTAssertEqual(days.summary(on: self.day(5)).currentStreak, 2)
    }

    func testFreshLedgerAndInvalidStateFailClosed() throws {
        let empty = AstroLocalSendDays()
        XCTAssertEqual(empty.summary(on: self.day(2)).activeDays, 0)
        XCTAssertEqual(empty.summary(on: self.day(2)).currentStreak, 0)
        XCTAssertEqual(empty.summary(on: self.day(2)).longestStreak, 0)
        for payload in [
            "{}",
            "{\"days\":[-1]}",
            "{\"days\":[20001,20001]}",
            "{\"days\":[20001,20000]}",
            "{\"days\":[20000,20030]}",
            "{\"days\":[\(Array(0 ... 30).map(String.init).joined(separator: ","))]}"
        ] {
            XCTAssertThrowsError(try JSONDecoder().decode(AstroLocalSendDays.self, from: Data(payload.utf8)))
        }
    }
}
