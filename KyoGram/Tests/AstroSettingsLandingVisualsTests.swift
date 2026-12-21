import XCTest

final class AstroSettingsLandingVisualsTests: XCTestCase {
    func testIconInkUsesVisibleBackground() {
        let light: UInt32 = 0xebebef
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0xffffff, alpha: 0.1, underlay: 0x07080a, primary: 0), light)
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0, alpha: 0.08, underlay: 0xf3f3f5, primary: 0xfafafa), 0)
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0x1c1c1d, alpha: 1, underlay: 0xffffff, primary: 0), light)
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0xffffff, alpha: 1, underlay: 0, primary: 0x222222), 0x222222)
    }

    func testSearchContrastUsesListOverlayThenTheTranslucentField() {
        let surface = AstroSettingsLandingVisuals.compositeRGB(background: 0x16151d, layers: [
            .init(rgb: 0xffffff, alpha: 0.1),
            .init(rgb: 0x574259, alpha: 0.45),
        ])
        XCTAssertEqual(surface, 0x403645)
        XCTAssertEqual(AstroSettingsLandingVisuals.searchInkFallback(.init(rgb: 0, alpha: 1), surface: surface, primary: 0, text: false), 0xebebef)
        XCTAssertEqual(AstroSettingsLandingVisuals.searchInkFallback(.init(rgb: 0x8f8f8f, alpha: 1), surface: surface, primary: 0, text: true), 0xebebef)
        XCTAssertNil(AstroSettingsLandingVisuals.searchInkFallback(.init(rgb: 0x8f8f8f, alpha: 1), surface: surface, primary: 0, text: false))
        XCTAssertEqual(AstroSettingsLandingVisuals.searchInkFallback(.init(rgb: 0xffffff, alpha: 0.25), surface: surface, primary: 0, text: true), 0xebebef)
    }

    func testSearchContrastKeepsGoodThemeInkAndRepairsVanishingLightThemeIcons() {
        let surface = AstroSettingsLandingVisuals.compositeRGB(background: 0xffffff, layers: [
            .init(rgb: 0, alpha: 0.15),
            .init(rgb: 0, alpha: 0.10),
        ])
        XCTAssertEqual(surface, 0xc3c3c3)
        XCTAssertNil(AstroSettingsLandingVisuals.searchInkFallback(.init(rgb: 0, alpha: 0.85), surface: surface, primary: 0, text: true))
        XCTAssertEqual(AstroSettingsLandingVisuals.searchInkFallback(.init(rgb: 0xffffff, alpha: 1), surface: surface, primary: 0x222222, text: false), 0x222222)
    }

    func testSearchFocusAndRelayoutCoalesceWithoutJumping() {
        func motion(_ canMove: Bool = true, focus: Bool, idle: Bool, inFlight: Bool = false, geometry: Bool) -> Bool {
            AstroSettingsLandingVisuals.animateSearch(canMove: canMove, focusChanged: focus, idleChanged: idle, inFlight: inFlight, geometryChanged: geometry)
        }
        XCTAssertTrue(motion(focus: true, idle: true, geometry: true))  // focus and keyboard resize together
        XCTAssertTrue(motion(focus: false, idle: false, inFlight: true, geometry: true))  // retarget in flight
        XCTAssertFalse(motion(focus: false, idle: true, geometry: true))  // initial layout
        XCTAssertFalse(motion(focus: false, idle: false, geometry: true))  // idle rotation
        XCTAssertFalse(motion(focus: true, idle: false, geometry: false))  // nonempty query
        XCTAssertFalse(motion(false, focus: true, idle: true, inFlight: true, geometry: true))  // Reduce Motion
    }
}
