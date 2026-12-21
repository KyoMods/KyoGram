import XCTest
@testable import ChatListUI

final class AstroChatListSwipePolicyTests: XCTestCase {
    func testHideDeleteAlsoHidesCommunityRemoveWhichDeletesTheChat() {
        for option: RevealOptionKey in [.delete, .removeFromCommunity] {
            XCTAssertTrue(RevealOptionKey.canReveal(option.rawValue, using: .standard))
            XCTAssertFalse(RevealOptionKey.canReveal(option.rawValue, using: .withoutDelete))
            XCTAssertFalse(RevealOptionKey.canReveal(option.rawValue, using: .disabled))
        }
    }

    func testDisableSwipesAlsoBlocksNonDeleteActions() {
        for option: RevealOptionKey in [.archive, .ungroup, .mute, .toggleMarkedUnread] {
            XCTAssertTrue(RevealOptionKey.canReveal(option.rawValue, using: .withoutDelete))
            XCTAssertFalse(RevealOptionKey.canReveal(option.rawValue, using: .disabled))
        }
    }
}
