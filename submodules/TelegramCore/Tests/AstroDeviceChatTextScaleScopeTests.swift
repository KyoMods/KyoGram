import Postbox
@testable import TelegramCore
import XCTest

final class AstroDeviceChatTextScaleScopeTests: XCTestCase {
    func testPriorityIsScopedByAccountRecordAndPeerIdentity() {
        let first = AccountRecordId(rawValue: 91)
        let second = AccountRecordId(rawValue: 92)
        let user = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(73))
        let sameNumberChannel = PeerId(namespace: Namespaces.Peer.CloudChannel, id: PeerId.Id._internalFromInt64Value(73))
        let key = astroDeviceChatTextScaleKey(accountRecordId: first, peerId: user)
        XCTAssertEqual(key, astroDeviceChatTextScaleKey(accountRecordId: first, peerId: user))
        XCTAssertNotEqual(key, astroDeviceChatTextScaleKey(accountRecordId: second, peerId: user))
        XCTAssertNotEqual(key, astroDeviceChatTextScaleKey(accountRecordId: first, peerId: sameNumberChannel))
        XCTAssertEqual(key.length, 20)
        XCTAssertEqual(key.getInt64(4), first.int64)
        XCTAssertEqual(key.getInt64(12), user.toInt64())
    }
}
