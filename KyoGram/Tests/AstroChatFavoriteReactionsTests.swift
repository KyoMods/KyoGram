import AstroSettings
import Foundation
import XCTest

final class AstroChatFavoriteReactionsTests: XCTestCase {
    func testReorderingPreservesExactRestrictedPositionsAndDoesNotAddMissingEmoji() {
        let order = AstroChatFavoriteReactions(["😂", "❤️", "👍"])
        let items = ["stars", "👍", "premium", "😎", "custom", "😂"]
        let ranked = order.reorderingExisting(items) { item -> String? in
            return ["👍", "😎", "😂"].contains(item) ? item : nil
        }
        XCTAssertEqual(ranked, ["stars", "😂", "premium", "👍", "custom", "😎"])
        XCTAssertEqual(Set(ranked), Set(items))
        XCTAssertFalse(ranked.contains("❤️"))
        XCTAssertEqual(AstroChatFavoriteReactions().reorderingExisting(items) { _ in "❤️" }, items)
    }

    func testSettingIsBoundedIdempotentAndDecodingSanitizesInvalidInput() throws {
        let existing = AstroChatFavoriteReactions(["❤️", "👍", "❤️", "foo", "😂"])
        XCTAssertEqual(existing.preferred, ["❤️", "👍", "😂"])
        XCTAssertNil(existing.setting("😎", enabled: true))
        XCTAssertEqual(existing.setting("👍", enabled: true), existing)
        XCTAssertEqual(existing.setting("👍", enabled: false)?.preferred, ["❤️", "😂"])
        let json = Data("{\"preferred\":[\"😀\",\"a\",\"😀\",\"❤️\",\"😎\",\"🥳\"]}".utf8)
        XCTAssertEqual(try JSONDecoder().decode(AstroChatFavoriteReactions.self, from: json).preferred, ["😀", "❤️", "😎"])
    }
}
