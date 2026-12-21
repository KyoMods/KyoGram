import ChatTitleActivityNode
import UIKit
import XCTest

/// Both the modern and classic chat title drive this node when the user
/// changes the typing style while the other participant is still typing.
final class KyoChatActivityStyleTests: XCTestCase {
    @MainActor
    func testSwitchingStyleMidTypingReplacesTheOldSubtitleWithoutOverlappingIt() throws {
        let title = ChatTitleActivityNode()
        _ = title.view
        let state = ChatTitleActivityNodeState.typingText(NSAttributedString(string: "Печатает…"), .blue)
        XCTAssertTrue(title.transitionToState(state, animation: .none, typingStyle: .standard))
        let original = try XCTUnwrap(title.subnodes?.first)

        // The title normally requests a slide; a style-only update isn't
        // a transition from one activity to another.
        XCTAssertTrue(title.transitionToState(state, animation: .slide, typingStyle: .wave))
        let replacement = try XCTUnwrap(title.subnodes?.first)
        XCTAssertEqual(title.subnodes?.count, 1)
        XCTAssertNil(original.supernode)
        XCTAssertFalse(original === replacement)
        XCTAssertNil(replacement.layer.animation(forKey: "opacity"))
        XCTAssertFalse(title.transitionToState(state, animation: .slide, typingStyle: .wave))
        XCTAssertTrue(title.subnodes?.first === replacement)

        XCTAssertTrue(title.transitionToState(state, animation: .none, typingStyle: .stationary))
        XCTAssertEqual(title.subnodes?.count, 1)
        XCTAssertNil(replacement.supernode)
    }

    @MainActor
    func testUpdatingOnlineSubtitleDoesNotPaintTwoStatusesForOneFrame() throws {
        let title = ChatTitleActivityNode()
        _ = title.view
        XCTAssertTrue(title.transitionToState(.info(NSAttributedString(string: "2 участника"), .generic), animation: .none))
        let first = try XCTUnwrap(title.subnodes?.first)
        XCTAssertTrue(title.transitionToState(.info(NSAttributedString(string: "3 участника"), .generic), animation: .crossfade))
        XCTAssertEqual(title.subnodes?.count, 1)
        XCTAssertNil(first.supernode)
        XCTAssertNil(title.subnodes?.first?.layer.animation(forKey: "opacity"))
    }
}
