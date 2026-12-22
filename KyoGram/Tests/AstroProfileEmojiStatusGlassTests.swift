import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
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

    func testReusedGiftPreviewReadsLivePreferenceAndOnlyCoversRenderedGifts() throws {
        let suite = "KyoGiftPreviewGlassTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroProfilePreferences(defaults: defaults)
        let first = CGRect(x: 12, y: 1, width: 18, height: 18)
        let second = CGRect(x: 31, y: 0, width: 18, height: 18)
        let expected = CGRect(x: 10.5, y: -1.5, width: 40, height: 22)
        func preview(_ account: Int64 = 10, frames: [CGRect] = [first, second], reduce: Bool = false, contrast: Bool = false) -> [CGRect] {
            preferences.giftPreviewGlassFrames(accountRecordId: account, decodedIconFrames: frames, reduceTransparency: reduce, increaseContrast: contrast)
        }
        XCTAssertEqual(preview(), [])
        preferences.setDecoration(.statusGlass, enabled: true, accountRecordId: 10)
        XCTAssertEqual(preview(), [], "Ordinary emoji glass is a separate setting.")
        preferences.setDecoration(.giftGlass, enabled: true, accountRecordId: 10)
        XCTAssertEqual(preview(), [expected])
        XCTAssertEqual(preview(20), [], "Another account cannot inherit the first account's setting.")
        XCTAssertEqual(preview(frames: []), [], "An undecoded placeholder supplies no eligible frame.")
        XCTAssertEqual(preview(frames: [.null, .zero, .infinite]), [])
        XCTAssertEqual(preview(frames: [first, .zero]), [first.insetBy(dx: -1.5, dy: -1.5)])
        XCTAssertEqual(preview(reduce: true), [])
        XCTAssertEqual(preview(contrast: true), [])
        preferences.setDecoration(.giftGlass, enabled: true, accountRecordId: 20)
        preferences.setDecoration(.giftGlass, enabled: false, accountRecordId: 10)
        XCTAssertEqual(preview(), [])
        XCTAssertEqual(preview(20), [expected])
    }

    func testOutOfOrderGiftDecodesDoNotGlassOverThePendingMiddleSlot() throws {
        let suite = "KyoGiftGaps.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = AstroProfilePreferences(defaults: defaults)
        prefs.setDecoration(.giftGlass, enabled: true, accountRecordId: 7)
        let slots = [12, 31, 50].map { CGRect(x: $0, y: 1, width: 18, height: 18) }
        for mask in 0 ..< 8 {
            let decoded = slots.indices.filter { (mask & (1 << $0)) != 0 }
            let frames = prefs.giftPreviewGlassFrames(accountRecordId: 7,
                decodedIconFrames: decoded.reversed().map { slots[$0] },
                reduceTransparency: false, increaseContrast: false)
            for i in slots.indices {
                let center = CGPoint(x: slots[i].midX, y: slots[i].midY)
                XCTAssertEqual(frames.contains { $0.contains(center) }, decoded.contains(i), "mask \(mask), slot \(i)")
            }
            XCTAssertEqual(frames.count, mask == 0 ? 0 : (mask == 5 ? 2 : 1))
        }
    }
}
