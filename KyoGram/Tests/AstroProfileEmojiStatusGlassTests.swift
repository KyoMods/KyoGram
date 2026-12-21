import Foundation
import XCTest
import AstroSettings

final class AstroProfileEmojiStatusGlassTests: XCTestCase {
    func testOnlyDecoratesTheDisplayedPeerStatus() {
        for collectible in [false, true] {
            for ids: (Int64?, Int64?) in [(nil, nil), (nil, 4), (4, nil), (3, 4)] {
                XCTAssertNil(AstroProfilePreferences.decorationForDisplayedEmojiStatus(displayedFileId: ids.0, peerStatusFileId: ids.1, isCollectible: collectible))
            }
        }
        XCTAssertEqual(AstroProfilePreferences.decorationForDisplayedEmojiStatus(displayedFileId: 4, peerStatusFileId: 4, isCollectible: false), .statusGlass)
        XCTAssertEqual(AstroProfilePreferences.decorationForDisplayedEmojiStatus(displayedFileId: 4, peerStatusFileId: 4, isCollectible: true), .giftGlass)
    }

    func testIndependentPerAccountOptInsAndAccessibility() throws {
        let suite = "AstroProfileEmojiStatusGlassTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = AstroProfilePreferences(defaults: defaults)
        func visible(_ collectible: Bool, account: Int64 = 10, reduce: Bool = false, contrast: Bool = false) -> Bool {
            guard let option = AstroProfilePreferences.decorationForDisplayedEmojiStatus(displayedFileId: 4, peerStatusFileId: 4, isCollectible: collectible) else { return false }
            return prefs.usesDecoration(option, accountRecordId: account, hasExistingContent: true, reduceTransparency: reduce, increaseContrast: contrast)
        }
        XCTAssertFalse(visible(false))
        XCTAssertFalse(visible(true))
        prefs.setDecoration(.statusGlass, enabled: true, accountRecordId: 10)
        XCTAssertTrue(visible(false))
        XCTAssertFalse(visible(true))
        XCTAssertFalse(visible(false, account: 11))
        XCTAssertFalse(visible(false, reduce: true))
        XCTAssertFalse(visible(false, contrast: true))
        prefs.setDecoration(.giftGlass, enabled: true, accountRecordId: 11)
        XCTAssertTrue(visible(true, account: 11))
        XCTAssertFalse(visible(true, account: 11, reduce: true))
        prefs.setDecoration(.statusGlass, enabled: false, accountRecordId: 10)
        XCTAssertFalse(visible(false))
    }
}
