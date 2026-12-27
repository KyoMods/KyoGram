import AstroSettings
import XCTest

final class AstroAppIconSelectionTests: XCTestCase {
    func testNativeCatalogueAndHomeScreenState() {
        XCTAssertEqual(KyoAppIcon.allCases.map(\.variantName), ["Classic", "OLED", "Frost", "Sunset", "Spring", "Summer", "Autumn", "Halloween", "Christmas", "Telegram"])
        XCTAssertNil(KyoAppIcon.classic.alternateName)
        XCTAssertEqual(KyoAppIcon.telegram.alternateName, "BlueIcon")
        for icon in KyoAppIcon.allCases {
            XCTAssertEqual(KyoAppIcon.selected(alternateName: icon.alternateName), icon)
        }
        // An installed legacy stock icon is not the new default.
        XCTAssertNil(KyoAppIcon.selected(alternateName: "PremiumBlack"))
    }

    func testDeviceFilteringKeepsImplicitPrimaryAndSortsByCatalogue() {
        XCTAssertEqual(KyoAppIcon.offered(registeredNames: []), [])
        XCTAssertEqual(KyoAppIcon.offered(registeredNames: ["BlueIcon", "Premium", "KyoGramFrost", "KyoGramOLED"]), [.classic, .oled, .frost, .telegram])
    }

    func testSuccessfulCallbackWithStaleReadbackKeepsConfirmedSelection() {
        var state = KyoAppIconSelection(alternateName: nil)
        XCTAssertTrue(state.begin(.oled))
        let id = state.requestID
        XCTAssertTrue(state.finish(requestID: id, success: true, alternateName: nil))
        XCTAssertEqual(state.selected, .oled)
        XCTAssertNil(state.pending)
        state.reconcile(requestID: id, alternateName: nil, final: false)
        XCTAssertEqual(state.selected, .oled)
        XCTAssertFalse(state.failed)
        state.reconcile(requestID: id, alternateName: "KyoGramOLED", final: true)
        XCTAssertEqual(state.selected, .oled)
        state.refresh(alternateName: "PremiumBlack")
        XCTAssertNil(state.selected, "A later external legacy selection must not turn into Classic")
    }

    func testUnconfirmedSuccessEventuallyAcceptsNativeStateWithoutError() {
        var state = KyoAppIconSelection(alternateName: "BlueIcon")
        XCTAssertTrue(state.begin(.classic))
        let id = state.requestID
        XCTAssertTrue(state.finish(requestID: id, success: true, alternateName: "BlueIcon"))
        XCTAssertEqual(state.selected, .classic)
        state.reconcile(requestID: id, alternateName: "BlueIcon", final: true)
        XCTAssertEqual(state.selected, .telegram)
        XCTAssertFalse(state.failed)
        state.refresh(alternateName: nil)
        XCTAssertEqual(state.selected, .classic)
    }

    func testNativeReadbackWinsOverErrorForAnAlternateAndPrimary() {
        var state = KyoAppIconSelection(alternateName: nil)
        XCTAssertTrue(state.begin(.telegram))
        XCTAssertFalse(state.finish(requestID: state.requestID, success: false, alternateName: "BlueIcon"))
        XCTAssertEqual(state.selected, .telegram)
        XCTAssertFalse(state.failed)
        XCTAssertTrue(state.begin(.classic))
        XCTAssertFalse(state.finish(requestID: state.requestID, success: false, alternateName: nil))
        XCTAssertEqual(state.selected, .classic)
        XCTAssertFalse(state.failed)
    }

    func testDelayedApplicationAfterErrorDoesNotFlashError() {
        var state = KyoAppIconSelection(alternateName: nil)
        XCTAssertTrue(state.begin(.frost))
        let id = state.requestID
        XCTAssertTrue(state.finish(requestID: id, success: false, alternateName: nil))
        XCTAssertFalse(state.failed)
        XCTAssertEqual(state.pending, .frost)
        XCTAssertFalse(state.begin(.summer))
        state.reconcile(requestID: id, alternateName: "KyoGramFrost", final: false)
        XCTAssertEqual(state.selected, .frost)
        XCTAssertNil(state.pending)
        state.reconcile(requestID: id, alternateName: "KyoGramFrost", final: true)
        XCTAssertFalse(state.failed)
    }

    func testGenuineFailureAndLateForegroundConfirmation() {
        var state = KyoAppIconSelection(alternateName: "BlueIcon")
        XCTAssertTrue(state.begin(.classic))
        let id = state.requestID
        XCTAssertTrue(state.finish(requestID: id, success: false, alternateName: "BlueIcon"))
        state.reconcile(requestID: id, alternateName: "BlueIcon", final: true)
        XCTAssertNil(state.pending)
        XCTAssertTrue(state.failed)
        XCTAssertEqual(state.selected, .telegram)
        state.refresh(alternateName: nil)
        XCTAssertEqual(state.selected, .classic)
        XCTAssertFalse(state.failed)
    }

    func testRapidTapsAndOldCallbacksCannotOverwriteNewRequest() {
        var state = KyoAppIconSelection(alternateName: nil)
        XCTAssertFalse(state.begin(.classic))
        XCTAssertTrue(state.begin(.autumn))
        let old = state.requestID
        XCTAssertFalse(state.begin(.christmas))
        XCTAssertTrue(state.finish(requestID: old, success: true, alternateName: nil))
        XCTAssertTrue(state.begin(.spring))
        let latest = state.requestID
        state.reconcile(requestID: old, alternateName: "KyoGramAutumn", final: true)
        XCTAssertFalse(state.finish(requestID: old, success: false, alternateName: nil))
        XCTAssertEqual(state.pending, .spring)
        XCTAssertFalse(state.failed)
        XCTAssertFalse(state.finish(requestID: latest, success: true, alternateName: "KyoGramSpring"))
        XCTAssertEqual(state.selected, .spring)
    }
}
