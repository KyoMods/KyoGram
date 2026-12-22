import XCTest
import ChatControllerInteraction
#if canImport(TelegramCore)
import TelegramCore
#endif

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

    func testPendingLocalSendDoesNotOutrankACloudReplyInTheSameSecond() {
        // Within each second local indices follow cloud indices.
        var frontier = KyoTextArrivalFrontier<Int>()
        frontier.include(1020, pendingLocalSend: false)
        frontier.include(1900, pendingLocalSend: true)
        func allows(_ index: Int, cloud: Bool = true) -> Bool {
            let previous = frontier.watermark(for: index, isCloud: cloud, timestamp: { Int32($0 / 1000) })
            return Window.isNewer(index, at: index, previousIds: [1020, 1900], previousNewest: previous)
        }
        XCTAssertTrue(allows(1021))
        XCTAssertFalse(allows(1020)) // known id
        XCTAssertFalse(allows(1019)) // older server row within this second
        XCTAssertFalse(allows(999)) // prior second
        XCTAssertFalse(allows(1021, cloud: false)) // other namespaces keep their order
        XCTAssertTrue(allows(2001))
    }

    #if canImport(TelegramCore)
    func testPostboxActualMessageIndexSortOrderDuringUnacknowledgedSend() {
        let peer = EnginePeer.Id(namespace: Namespaces.Peer.CloudUser, id: ._internalFromInt64Value(77))
        func index(_ namespace: EngineMessage.Id.Namespace, _ id: Int32) -> EngineMessage.Index {
            .init(id: .init(peerId: peer, namespace: namespace, id: id), timestamp: 100)
        }
        let older = index(Namespaces.Message.Cloud, 40)
        let reply = index(Namespaces.Message.Cloud, 41)
        let pending = index(Namespaces.Message.Local, 1)
        XCTAssertLessThan(reply, pending) // original max(all) loses this reply
        var frontier = KyoTextArrivalFrontier<EngineMessage.Index>()
        frontier.include(older, pendingLocalSend: false)
        frontier.include(pending, pendingLocalSend: true)
        XCTAssertEqual(frontier.watermark(for: reply, isCloud: true, timestamp: \.timestamp), older)
    }
    #endif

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
