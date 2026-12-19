import AstroSettings
import Foundation
import XCTest

final class AstroReplyReminderTests: XCTestCase {
    func testIdentifiersAreScopedToOneAccountAndConversation() {
        let first = AstroReplyReminder(accountId: 1, peerId: 100)
        let updated = AstroReplyReminder(accountId: 1, peerId: 100)
        let otherChat = AstroReplyReminder(accountId: 1, peerId: 200)
        let otherAccount = AstroReplyReminder(accountId: 11, peerId: 100)
        XCTAssertEqual(first.identifier, updated.identifier)
        XCTAssertNotEqual(first.identifier, otherChat.identifier)
        XCTAssertTrue(first.identifier.hasPrefix(AstroReplyReminder.accountPrefix(1)))
        XCTAssertFalse(otherAccount.identifier.hasPrefix(AstroReplyReminder.accountPrefix(1)))
        XCTAssertTrue(AstroReplyReminder.ownsIdentifier(first.identifier))
        XCTAssertTrue(AstroReplyReminder.ownsIdentifier(AstroReplyReminder(accountId: -1, peerId: 100).identifier))
        XCTAssertFalse(AstroReplyReminder.ownsIdentifier("remoteNotification.1.100"))
        XCTAssertFalse(AstroReplyReminder.ownsIdentifier(AstroReplyReminder.accountPrefix(1) + "100.other"))
    }

    func testUserChoicesAreOneShotRelativeIntervals() {
        XCTAssertEqual(AstroReplyReminder.Delay.allCases.map(\.rawValue), [3600, 10800, 86400])
    }
}
