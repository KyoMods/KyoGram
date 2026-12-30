import Foundation
import KyoSettings
import XCTest

final class KyoAutoReplyTests: XCTestCase {
    private func makeFixture() throws -> (defaults: UserDefaults, suite: String, dir: URL, store: KyoAutoReplyStore, calendar: Calendar) {
        let suite = "KyoAutoReplyTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("KyoAutoReplyTests-\(UUID().uuidString)", isDirectory: true)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 3 * 3600))
        return (defaults, suite, dir, KyoAutoReplyStore(defaults: defaults, directory: dir), calendar)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, calendar: Calendar) throws -> Date {
        let components = DateComponents(calendar: calendar, timeZone: calendar.timeZone, year: year, month: month, day: day, hour: hour, minute: minute, second: 0)
        return try XCTUnwrap(components.date)
    }

    func testFirstMessageAndMidnightBoundaryRollover2359To0000() throws {
        let f = try makeFixture()
        defer {
            f.defaults.removePersistentDomain(forName: f.suite)
            try? FileManager.default.removeItem(at: f.dir)
        }

        let enabledAt = try date(2026, 12, 30, 23, 50, calendar: f.calendar)
        f.store.setReplyText("  Hi! I'll reply soon.  ", accountId: 42)
        f.store.setEnabled(true, accountId: 42, now: enabledAt)

        // First message ever at 23:59 -> replies.
        let t2359 = try date(2026, 12, 30, 23, 59, calendar: f.calendar)
        let first = try XCTUnwrap(f.store.tryReserveReply(accountId: 42, peerId: 1001, messageTimestamp: t2359.timeIntervalSince1970, now: t2359, calendar: f.calendar))
        XCTAssertEqual(first.text, "Hi! I'll reply soon.")
        XCTAssertNil(first.previousDay)
        XCTAssertEqual(first.reservedDay, KyoAutoReplyDay(year: 2026, month: 12, day: 30))

        // Second message same minute (or burst) -> suppressed.
        let burst = t2359.addingTimeInterval(20)
        XCTAssertNil(f.store.tryReserveReply(accountId: 42, peerId: 1001, messageTimestamp: burst.timeIntervalSince1970, now: burst, calendar: f.calendar))

        // Same user writes right after midnight at 00:00 -> MUST reply again!
        let t0000 = try date(2026, 12, 31, 0, 0, calendar: f.calendar)
        let nextDay = try XCTUnwrap(f.store.tryReserveReply(accountId: 42, peerId: 1001, messageTimestamp: t0000.timeIntervalSince1970, now: t0000, calendar: f.calendar))
        XCTAssertEqual(nextDay.previousDay, KyoAutoReplyDay(year: 2026, month: 12, day: 30))
        XCTAssertEqual(nextDay.reservedDay, KyoAutoReplyDay(year: 2026, month: 12, day: 31))

        // Follow-up on the new day -> suppressed again.
        let t0005 = try date(2026, 12, 31, 0, 5, calendar: f.calendar)
        XCTAssertNil(f.store.tryReserveReply(accountId: 42, peerId: 1001, messageTimestamp: t0005.timeIntervalSince1970, now: t0005, calendar: f.calendar))

        // Different user at 00:05 -> still receives their first reply.
        XCTAssertNotNil(f.store.tryReserveReply(accountId: 42, peerId: 1002, messageTimestamp: t0005.timeIntervalSince1970, now: t0005, calendar: f.calendar))

        // Persisted across a fresh instance.
        let reloaded = KyoAutoReplyStore(defaults: f.defaults, directory: f.dir)
        XCTAssertEqual(reloaded.repliedPeerCount(accountId: 42), 2)
        XCTAssertNil(reloaded.tryReserveReply(accountId: 42, peerId: 1001, messageTimestamp: t0005.timeIntervalSince1970, now: t0005, calendar: f.calendar))
    }

    func testDisabledEmptyStalePreOptInAndFutureMessagesAreRejected() throws {
        let f = try makeFixture()
        defer {
            f.defaults.removePersistentDomain(forName: f.suite)
            try? FileManager.default.removeItem(at: f.dir)
        }

        let now = try date(2026, 12, 30, 12, 0, calendar: f.calendar)
        // Disabled by default.
        XCTAssertFalse(f.store.isEnabled(accountId: 1))
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 5, messageTimestamp: now.timeIntervalSince1970, now: now, calendar: f.calendar))

        // Enabled with empty text.
        f.store.setEnabled(true, accountId: 1, now: now)
        XCTAssertFalse(f.store.setReplyText(String(repeating: "a", count: KyoAutoReplyStore.characterLimit + 1), accountId: 1))
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 5, messageTimestamp: now.timeIntervalSince1970, now: now, calendar: f.calendar))

        f.store.setReplyText("Busy", accountId: 1)
        // Before enabledAt.
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 5, messageTimestamp: now.addingTimeInterval(-10).timeIntervalSince1970, now: now, calendar: f.calendar))
        // Stale > 5 min even if enabled earlier.
        let earlier = now.addingTimeInterval(-600)
        f.store.setEnabled(false, accountId: 1)
        f.store.setEnabled(true, accountId: 1, now: earlier)
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 5, messageTimestamp: now.addingTimeInterval(-301).timeIntervalSince1970, now: now, calendar: f.calendar))
        // Far future > 30s.
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 5, messageTimestamp: now.addingTimeInterval(45).timeIntervalSince1970, now: now, calendar: f.calendar))
        // Valid peer 0 rejected.
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 0, messageTimestamp: now.timeIntervalSince1970, now: now, calendar: f.calendar))
    }

    func testRollbackAccountIsolationResetAndLogoutClear() throws {
        let f = try makeFixture()
        defer {
            f.defaults.removePersistentDomain(forName: f.suite)
            try? FileManager.default.removeItem(at: f.dir)
        }

        let day1 = try date(2026, 12, 30, 14, 0, calendar: f.calendar)
        let day2 = try date(2026, 12, 31, 14, 0, calendar: f.calendar)
        f.store.setReplyText("Auto", accountId: 1)
        f.store.setEnabled(true, accountId: 1, now: day1)
        f.store.setReplyText("Other", accountId: 2)
        f.store.setEnabled(true, accountId: 2, now: day1)

        let r1 = try XCTUnwrap(f.store.tryReserveReply(accountId: 1, peerId: 99, messageTimestamp: day1.timeIntervalSince1970, now: day1, calendar: f.calendar))
        f.store.rollbackReservation(r1, accountId: 1)
        XCTAssertEqual(f.store.repliedPeerCount(accountId: 1), 0)

        let r1Again = try XCTUnwrap(f.store.tryReserveReply(accountId: 1, peerId: 99, messageTimestamp: day1.timeIntervalSince1970, now: day1, calendar: f.calendar))
        let r2 = try XCTUnwrap(f.store.tryReserveReply(accountId: 1, peerId: 99, messageTimestamp: day2.timeIntervalSince1970, now: day2, calendar: f.calendar))
        // Stale rollback must not erase a newer day's reservation.
        f.store.rollbackReservation(r1Again, accountId: 1)
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 99, messageTimestamp: day2.timeIntervalSince1970, now: day2, calendar: f.calendar))
        XCTAssertEqual(r2.reservedDay, KyoAutoReplyDay(year: 2026, month: 12, day: 31))

        // Account 2 is isolated.
        XCTAssertNotNil(f.store.tryReserveReply(accountId: 2, peerId: 99, messageTimestamp: day1.timeIntervalSince1970, now: day1, calendar: f.calendar))

        // Reset history keeps settings intact.
        XCTAssertTrue(f.store.clearHistory(accountId: 1))
        XCTAssertTrue(f.store.isEnabled(accountId: 1))
        XCTAssertEqual(f.store.replyText(accountId: 1), "Auto")
        XCTAssertEqual(f.store.repliedPeerCount(accountId: 1), 0)

        // Logout clears settings, history, and blocks further replies.
        f.store.clear(accountId: 1, removeSettings: true, logout: true)
        XCTAssertFalse(f.store.isEnabled(accountId: 1))
        XCTAssertEqual(f.store.replyText(accountId: 1), "")
        XCTAssertNil(f.store.tryReserveReply(accountId: 1, peerId: 77, messageTimestamp: day2.timeIntervalSince1970, now: day2, calendar: f.calendar))
        // Account 2 untouched.
        XCTAssertTrue(f.store.isEnabled(accountId: 2))
    }

    func testHistoryPrunesOldestEntriesAtLimit() throws {
        let f = try makeFixture()
        defer {
            f.defaults.removePersistentDomain(forName: f.suite)
            try? FileManager.default.removeItem(at: f.dir)
        }

        let day1 = try date(2026, 12, 30, 10, 0, calendar: f.calendar)
        f.store.setReplyText("Hi", accountId: 9)
        f.store.setEnabled(true, accountId: 9, now: day1)
        for peer in 1...KyoAutoReplyStore.peerHistoryLimit {
            XCTAssertNotNil(f.store.tryReserveReply(accountId: 9, peerId: Int64(peer), messageTimestamp: day1.timeIntervalSince1970, now: day1, calendar: f.calendar))
        }
        let day2 = try date(2026, 12, 31, 10, 0, calendar: f.calendar)
        XCTAssertNotNil(f.store.tryReserveReply(accountId: 9, peerId: 99_999, messageTimestamp: day2.timeIntervalSince1970, now: day2, calendar: f.calendar))
        XCTAssertEqual(f.store.repliedPeerCount(accountId: 9), KyoAutoReplyStore.peerHistoryLimit)
    }
}
