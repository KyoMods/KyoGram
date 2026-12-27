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

    func testOnlyAConfirmedNativeChangeUpdatesSelection() {
        var state = KyoAppIconSelection(alternateName: nil)
        XCTAssertFalse(state.begin(.classic))
        XCTAssertTrue(state.begin(.oled))
        XCTAssertFalse(state.begin(.frost))
        XCTAssertEqual(state.selected, .classic)
        state.finish(success: false, alternateName: nil)
        XCTAssertTrue(state.failed)
        XCTAssertNil(state.pending)
        XCTAssertEqual(state.selected, .classic)
        XCTAssertTrue(state.begin(.telegram))
        state.finish(success: true, alternateName: "BlueIcon")
        XCTAssertFalse(state.failed)
        XCTAssertEqual(state.selected, .telegram)
        XCTAssertTrue(state.begin(.classic))
        state.finish(success: true, alternateName: nil)
        XCTAssertEqual(state.selected, .classic)
        state.refresh(alternateName: "PremiumBlack")
        XCTAssertNil(state.selected)
        XCTAssertTrue(state.begin(.frost))
        state.finish(success: true, alternateName: "PremiumBlack")
        XCTAssertNil(state.selected)
        XCTAssertTrue(state.failed)
    }
}
