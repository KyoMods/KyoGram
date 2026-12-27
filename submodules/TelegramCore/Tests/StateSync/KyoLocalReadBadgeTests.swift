import XCTest
import Postbox
import SwiftSignalKit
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
        // Subscribe first: the existing chat list must update without being recreated.
        let counts = fixture.observe(fixture.postbox.tailChatListView(
            groupId: .root, count: 10, summaryComponents: ChatListEntrySummaryComponents(),
            accountPeerId: StateSyncFixture.accountPeerId
        ) |> mapToSignal { view, _ -> Signal<Int32, NoError> in
            let list = EngineChatList(view, accountPeerId: StateSyncFixture.accountPeerId)
            return kyoApplyLocalReadMarks(postbox: fixture.postbox, items: list.items, peers: [peer])
            |> map { items in
                items.first(where: { $0.id == .chatList(peer) })?.readCounters?.count ?? -1
            }
        })
        XCTAssertEqual(counts.wait(until: { $0.last == 2 }).last, 2)
        // Same cursor writer used by the real history node when the visible row changes.
        fixture.transaction { transaction -> Void in
            for id: Int32 in [40, 20] {
                kyoAdvanceLocalReadMark(transaction: transaction, messageId: MessageId(peerId: peer, namespace: Namespaces.Message.Cloud, id: id))
            }
        }
        XCTAssertEqual(counts.wait(until: { $0.last == 0 }).last, 0)
        fixture.transaction { transaction -> Void in
            XCTAssertEqual(kyoStoredLocalReadMark(transaction: transaction, peerId: peer)?.throughId, 40)
            XCTAssertNil(kyoStoredLocalReadMark(transaction: transaction, peerId: other))
        }
        XCTAssertEqual(fixture.combinedReadState(peer), original)
        // No receipt was enqueued by recording or displaying the local mark.
        XCTAssertNil(fixture.transaction { $0.getIncomingReadStateSynchronizationOperation(peer) } ?? nil)
        message(70, incoming: false)
        message(91, incoming: true)
        fixture.seedReadState(peerId: peer, maxIncomingReadId: 10, maxOutgoingReadId: 10, maxKnownId: 91, count: 3)
        XCTAssertEqual(counts.wait(until: { $0.last == 1 }).last, 1)
        XCTAssertEqual(fixture.combinedReadState(peer)?.count, 3)
    }
}
