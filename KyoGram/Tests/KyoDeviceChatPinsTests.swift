import KyoSettings
import Foundation
import XCTest

final class KyoDeviceChatPinsTests: XCTestCase {
    func testOrderingPersistenceIndependenceAndUnpinning() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = KyoDeviceChatPins(directory: directory)
        XCTAssertEqual(store.setPinned(true, peerId: 7, accountId: 1), .saved)
        XCTAssertEqual(store.setPinned(true, peerId: 8, accountId: 1), .saved)
        XCTAssertEqual(store.setPinned(true, peerId: 7, accountId: 1), .saved)
        XCTAssertEqual(store.setPinned(true, peerId: 9, accountId: 2), .saved)
        XCTAssertEqual(KyoDeviceChatPins(directory: directory).peerIds(accountId: 1), [8, 7])
        XCTAssertEqual(store.peerIds(accountId: 2), [9])
        XCTAssertEqual(store.setPinned(false, peerId: 8, accountId: 1), .saved)
        XCTAssertEqual(store.peerIds(accountId: 1), [7])
        XCTAssertTrue(store.clear(accountId: 1))
        XCTAssertEqual(store.peerIds(accountId: 1), [])
        XCTAssertEqual(store.peerIds(accountId: 2), [9])
    }

    func testServerPinsAndIneligibleOrDuplicateIDsNeverEnterLocalDisplayOrder() {
        XCTAssertEqual(
            KyoDeviceChatPins.displayOrder(references: [4, 3, 5, 1, 3, 2], eligible: [1, 2, 3, 4], serverPinned: [4, 2]),
            [3, 1]
        )
    }

    func testIndependentLimitAndLogoutRejectPendingWrites() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = KyoDeviceChatPins(directory: directory)
        for id in 1...KyoDeviceChatPins.limit {
            XCTAssertEqual(store.setPinned(true, peerId: Int64(id), accountId: 1), .saved)
        }
        XCTAssertEqual(store.setPinned(true, peerId: 100, accountId: 1), .limitReached)
        XCTAssertEqual(store.setPinned(true, peerId: 100, accountId: 2), .saved)
        XCTAssertTrue(store.clear(accountId: 1, logout: true))
        XCTAssertEqual(store.setPinned(true, peerId: 100, accountId: 1), .unavailable)
        XCTAssertEqual(KyoDeviceChatPins(directory: directory).peerIds(accountId: 1), [])
        XCTAssertEqual(store.peerIds(accountId: 2), [100])
    }
}
