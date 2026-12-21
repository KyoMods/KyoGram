import XCTest
import ChatControllerInteraction

final class KyoTextArrivalWindowTests: XCTestCase {
    private typealias Window = KyoTextArrivalWindow<Int>

    func testOnlyPreviouslyUnseenMessagesBeyondNewestAreEligible() {
        let ids: Set<Int> = [5]
        XCTAssertFalse(Window.isNewer(5, at: 11, previousIds: ids, previousNewest: 10)) // edit or move
        XCTAssertFalse(Window.isNewer(4, at: 9, previousIds: ids, previousNewest: 10))  // older page
        XCTAssertFalse(Window.isNewer(8, at: 10, previousIds: ids, previousNewest: 10))
        XCTAssertTrue(Window.isNewer(8, at: 11, previousIds: ids, previousNewest: 10))
        XCTAssertTrue(Window.isNewer(1, at: 10, previousIds: [], previousNewest: nil as Int?))
    }

    func testAnEmptyChatCanAnimateItsFirstLiveTextWhileLandingAtTheNewestEdge() {
        var window = Window()
        XCTAssertTrue(Window.allowsArrivalDuringScroll(scrolledToIndex: false, automaticEndAfterEmptyHistory: false))
        XCTAssertFalse(Window.allowsArrivalDuringScroll(scrolledToIndex: true, automaticEndAfterEmptyHistory: false))
        let allowsFirstLiveText = Window.allowsArrivalDuringScroll(scrolledToIndex: true, automaticEndAfterEmptyHistory: true)
        XCTAssertTrue(allowsFirstLiveText)
        if allowsFirstLiveText && Window.isNewer(1, at: 1, previousIds: [], previousNewest: nil) {
            window.record([1], now: 1)
        }
        XCTAssertTrue(window.consume(1, now: 1.2))
        XCTAssertFalse(window.consume(1, now: 1.3))
    }

    func testDeferredNodesConsumeOnlyTheirOwnMessageOnceAndBeforeExpiry() {
        var window = Window()
        window.record([4, 5, 6], now: 1)
        XCTAssertFalse(window.consume(42, now: 1.1))
        XCTAssertTrue(window.consume(5, now: 1.2))
        XCTAssertFalse(window.consume(5, now: 1.21))
        XCTAssertTrue(window.consume(4, now: 1.99))
        XCTAssertFalse(window.consume(6, now: 2))
        XCTAssertFalse(window.hasPending)
    }

    func testBurstRetainsOnlyNewest64IncludingAcrossRecords() {
        var window = Window()
        window.record(Array(0 ..< 80), now: 1)
        window.record(Array(80 ..< 96), now: 1.5)
        XCTAssertFalse(window.consume(31, now: 1.6))
        for id in 32 ..< 96 {
            XCTAssertTrue(window.consume(id, now: 1.6), "message id: \(id)")
        }
        XCTAssertFalse(window.hasPending)
    }

    func testCoverAndSeparateChatCannotReplayAnotherChatsArrival() {
        var firstChat = Window()
        var secondChat = Window()
        firstChat.record([7], now: 1)
        XCTAssertFalse(secondChat.consume(7, now: 1.2))
        firstChat.reset()
        XCTAssertFalse(firstChat.consume(7, now: 1.2))
        secondChat.record([7], now: 2)
        XCTAssertTrue(secondChat.consume(7, now: 2.2))
    }
}
