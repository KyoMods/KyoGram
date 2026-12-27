import XCTest
import Postbox
@testable import TelegramCore

final class KyoLocalReadBadgeTests: XCTestCase {
    func testVisibleMessageThenReturnToListAndNewIncoming() throws {
        let fixture = try StateSyncFixture(name: "ghost-local-badge")
        defer { _ = fixture.close() }
        let peer = StateSyncFixture.userPeerId(2345)
        let other = StateSyncFixture.userPeerId(2346)
        fixture.seedPeers([StateSyncFixture.makeUser(id: peer, firstName: "Peer")])
        fixture.seedChat(peerId: peer)
        func message(_ id: Int32, incoming: Bool) {
            fixture.storeMessage(peerId: peer, id: id, timestamp: 1_700_000_000 + id,
                                 authorId: incoming ? peer : StateSyncFixture.accountPeerId,
                                 text: "", incoming: incoming)
        }
        message(20, incoming: true)
        message(30, incoming: false)
        message(40, incoming: true)
        fixture.seedReadState(peerId: peer, maxIncomingReadId: 10, maxOutgoingReadId: 10, maxKnownId: 40, count: 2)
        fixture.removeAllHoles(peerId: peer)
        let original = try XCTUnwrap(fixture.combinedReadState(peer))
        // Same cursor writer used by the real history node when the visible row changes.
        fixture.transaction { transaction -> Void in
            for id: Int32 in [40, 20] {
                kyoAdvanceLocalReadMark(transaction: transaction, messageId: MessageId(peerId: peer, namespace: Namespaces.Message.Cloud, id: id))
            }
        }
        func listCount() -> Int32? {
            return fixture.transaction { transaction -> Int32? in
                guard let mark = kyoStoredLocalReadMark(transaction: transaction, peerId: peer),
                      let raw = transaction.getCombinedPeerReadState(peer) else { return nil }
                XCTAssertEqual(mark.throughId, 40)
                XCTAssertNil(kyoStoredLocalReadMark(transaction: transaction, peerId: other))
                return (kyoProjectedLocalReadState(transaction: transaction, peerId: peer, mark: mark, state: raw) ?? raw).count
            } ?? nil
        }
        XCTAssertEqual(listCount(), 0)
        XCTAssertEqual(fixture.combinedReadState(peer), original)
        // No receipt was enqueued by recording or displaying the local mark.
        XCTAssertNil(fixture.transaction { $0.getIncomingReadStateSynchronizationOperation(peer) } ?? nil)
        message(70, incoming: false)
        message(91, incoming: true)
        fixture.seedReadState(peerId: peer, maxIncomingReadId: 10, maxOutgoingReadId: 10, maxKnownId: 91, count: 3)
        XCTAssertEqual(listCount(), 1)
        XCTAssertEqual(fixture.combinedReadState(peer)?.count, 3)
    }
}
