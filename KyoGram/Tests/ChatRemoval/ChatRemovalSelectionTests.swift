import XCTest

final class ChatRemovalSelectionTests: XCTestCase {
    func testRealOrUnrelatedDeletion() {
        XCTAssertEqual(KyoChatDeleteSelection.matchedIds(members: [7], confirmed: [7, 9], remaining: [8]), [7])
        XCTAssertTrue(KyoChatDeleteSelection.matchedIds(members: [7], confirmed: [2], remaining: [8]).isEmpty)
        XCTAssertTrue(KyoChatDeleteSelection.matchedIds(members: [7], confirmed: [7], remaining: [7, 8]).isEmpty)
    }

    func testAlbumsHideOnlyWhenEntireRowDisappears() {
        XCTAssertTrue(KyoChatDeleteSelection.matchedIds(members: [7, 8], confirmed: [7], remaining: [8]).isEmpty)
        XCTAssertEqual(KyoChatDeleteSelection.matchedIds(members: [7, 8], confirmed: [7, 8], remaining: []), [7, 8])
        XCTAssertEqual(KyoChatDeleteSelection.matchedIds(members: [7, 8], confirmed: [7], remaining: []), [7])
    }

    func testRetiringRowStaysHiddenOnRelayoutButNotReuse() {
        var visibility = ChatMessageRemovalVisibility()
        XCTAssertFalse(visibility.retire(members: []))
        XCTAssertTrue(visibility.retire(members: [7, 8]))
        XCTAssertFalse(visibility.retire(members: [7, 8]))
        XCTAssertFalse(visibility.restore(replacingWith: [8, 7]))
        XCTAssertEqual(visibility.retiredMembers, [7, 8])
        XCTAssertTrue(visibility.restore(replacingWith: [8]))
        XCTAssertNil(visibility.retiredMembers)
        XCTAssertTrue(visibility.retire(members: [9]))
        XCTAssertTrue(visibility.restore())
        XCTAssertFalse(visibility.restore())
    }

    func testOnlyRecentDeadlinesQualify() {
        let now: Int32 = 1_800_000_000
        XCTAssertTrue(KyoChatDeleteSelection.timerJustExpired(deadline: now, now: now))
        XCTAssertTrue(KyoChatDeleteSelection.timerJustExpired(deadline: now - 2, now: now))
        XCTAssertTrue(KyoChatDeleteSelection.timerJustExpired(deadline: now + 1, now: now))
        XCTAssertFalse(KyoChatDeleteSelection.timerJustExpired(deadline: now + 60, now: now))
        XCTAssertFalse(KyoChatDeleteSelection.timerJustExpired(deadline: now - 60, now: now))
        XCTAssertFalse(KyoChatDeleteSelection.timerJustExpired(deadline: .max, now: .min))
    }
}
