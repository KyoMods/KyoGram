import KyoSettings
import Foundation
import XCTest

final class KyoReplyReminderTests: XCTestCase {
    func testIdentifiersAreScopedToOneAccountAndConversation() {
        let first = KyoReplyReminder(accountId: 1, peerId: 100)
        let updated = KyoReplyReminder(accountId: 1, peerId: 100)
        let otherChat = KyoReplyReminder(accountId: 1, peerId: 200)
        let otherAccount = KyoReplyReminder(accountId: 11, peerId: 100)
        XCTAssertEqual(first.identifier, updated.identifier)
        XCTAssertNotEqual(first.identifier, otherChat.identifier)
        XCTAssertTrue(first.identifier.hasPrefix(KyoReplyReminder.accountPrefix(1)))
        XCTAssertFalse(otherAccount.identifier.hasPrefix(KyoReplyReminder.accountPrefix(1)))
        XCTAssertTrue(KyoReplyReminder.ownsIdentifier(first.identifier))
        XCTAssertTrue(KyoReplyReminder.ownsIdentifier(KyoReplyReminder(accountId: -1, peerId: 100).identifier))
        XCTAssertFalse(KyoReplyReminder.ownsIdentifier("remoteNotification.1.100"))
        XCTAssertFalse(KyoReplyReminder.ownsIdentifier(KyoReplyReminder.accountPrefix(1) + "100.other"))
    }

    func testLatestReminderIntentWinsAndNeverAffectsAnotherAccount() throws {
        let gate = KyoReplyReminderIntents()
        let reminder = KyoReplyReminder(accountId: 1, peerId: 100)
        let other = KyoReplyReminder(accountId: 2, peerId: 100)
        let first = try XCTUnwrap(gate.replace(reminder))
        let otherToken = try XCTUnwrap(gate.replace(other))
        let cancellation = try XCTUnwrap(gate.replace(reminder))
        XCTAssertFalse(gate.accepts(reminder, token: first))
        XCTAssertTrue(gate.accepts(reminder, token: cancellation))
        let newSchedule = try XCTUnwrap(gate.replace(reminder))
        XCTAssertFalse(gate.accepts(reminder, token: cancellation))
        XCTAssertTrue(gate.accepts(reminder, token: newSchedule))
        let requestId = reminder.requestIdentifier(token: newSchedule)
        XCTAssertTrue(reminder.includesRequest(requestId))
        XCTAssertTrue(KyoReplyReminder.ownsIdentifier(requestId))
        XCTAssertFalse(other.includesRequest(requestId))
        gate.clear(accountId: 1)
        XCTAssertFalse(gate.accepts(reminder, token: newSchedule))
        XCTAssertNil(gate.replace(reminder))
        XCTAssertTrue(gate.accepts(other, token: otherToken))
    }

    func testUserChoicesAreOneShotRelativeIntervals() {
        XCTAssertEqual(KyoReplyReminder.Delay.allCases.map(\.rawValue), [3600, 10800, 86400])
    }
}
