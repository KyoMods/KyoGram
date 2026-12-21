import XCTest

final class AstroSettingsLandingVisualsTests: XCTestCase {
    func testIconInkUsesVisibleBackground() {
        let light: UInt32 = 0xebebef
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0xffffff, alpha: 0.1, underlay: 0x07080a, primary: 0), light)
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0, alpha: 0.08, underlay: 0xf3f3f5, primary: 0xfafafa), 0)
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0x1c1c1d, alpha: 1, underlay: 0xffffff, primary: 0), light)
        XCTAssertEqual(AstroSettingsLandingVisuals.outlineRGB(fill: 0xffffff, alpha: 1, underlay: 0, primary: 0x222222), 0x222222)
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
