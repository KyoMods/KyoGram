import Foundation
import XCTest
import AstroSettings

final class AstroWallpaperEffectLayoutTests: XCTestCase {
    func testWinterVisibilityTruthTable() {
        // A disabled, covered or critically constrained chat must not build decoration.
        // Reduce Motion / power saving stops motion, not the user's static garland.
        for enabled in [false, true] {
            for visible in [false, true] {
                for still in [false, true] {
                    for critical in [false, true] {
                        let expected: AstroWinterPresentation
                        if !enabled || !visible || critical {
                            expected = .hidden
                        } else {
                            expected = still ? .still : .animated
                        }
                        XCTAssertEqual(
                            AstroWallpaperEffectLayout.winterPresentation(
                                enabled: enabled, visibleAndActive: visible, preferStill: still, critical: critical
                            ),
                            expected,
                            "enabled=\(enabled), visible=\(visible), preferStill=\(still), critical=\(critical)"
                        )
                    }
                }
            }
        }
    }

    func testGlowKeepsStaticInkForMotionAndEnergyLimitsButNeverBehindLockOrInHighContrast() {
        for enabled in [false, true] {
            for active in [false, true] {
                for still in [false, true] {
                    for suppressTint in [false, true] {
                        for critical in [false, true] {
                            let expected: AstroWallpaperEffectPresentation
                            if !enabled || !active || suppressTint || critical { expected = .hidden }
                            else { expected = still ? .still : .animated }
                            XCTAssertEqual(AstroWallpaperEffectLayout.glowPresentation(
                                enabled: enabled, visibleAndActive: active, preferStill: still,
                                suppressTint: suppressTint, critical: critical
                            ), expected)
                        }
                    }
                }
            }
        }
    }

    func testGlowDoesNotVanishOnLaterGradientAndPatternStops() {
        let accent: UInt32 = 0x9cc8ff
        let colors: [UInt32] = [0x151522, accent, 0x3c4656]
        let ink = AstroWallpaperEffectLayout.glowRGB(accent: accent, surfaceIsDark: true, surfaceColors: colors)
        XCTAssertNotEqual(ink, accent)
        for stop in colors {
            XCTAssertTrue([0, 8, 16].contains { shift in
                abs(Int((ink >> shift) & 255) - Int((stop >> shift) & 255)) >= 64
            })
        }
        XCTAssertEqual(ink, AstroWallpaperEffectLayout.glowRGB(accent: accent, surfaceIsDark: true, surfaceColors: colors.reversed()))
        XCTAssertEqual(accent, AstroWallpaperEffectLayout.glowRGB(accent: accent, surfaceIsDark: true, surfaceColors: [0x121212, 0x393529]))
    }

    func testGarlandAndSnowStartBelowPinnedHeader() throws {
        for top: CGFloat in [0, 94, 185, 287] {
            let layout = try XCTUnwrap(AstroWallpaperEffectLayout(size: CGSize(width: 390, height: 844), visibleTop: top))
            XCTAssertGreaterThan(layout.garlandY, top)
            XCTAssertGreaterThan(layout.emitterY, top)
            XCTAssertGreaterThan(layout.fallSpeed * CGFloat(layout.snowLifetime), layout.size.height - layout.emitterY)
        }
    }

    func testEmptyOrCoveredLayoutDoesNotCreateAnEmitter() {
        for (size, top): (CGSize, CGFloat) in [(.zero, 0), (CGSize(width: 390, height: 844), 826), (CGSize(width: 300, height: CGFloat.nan), 0), (CGSize(width: 300, height: 600), .infinity)] {
            XCTAssertNil(AstroWallpaperEffectLayout(size: size, visibleTop: top))
        }
    }

    func testGlowActuallyTravelsAcrossChatAndStaysBoundedOnTablet() throws {
        for size in [CGSize(width: 375, height: 812), CGSize(width: 1280, height: 900)] {
            let layout = try XCTUnwrap(AstroWallpaperEffectLayout(size: size, visibleTop: 94))
            XCTAssertGreaterThan(layout.glowEnd.x - layout.glowStart.x, size.width * 0.5)
            XCTAssertGreaterThan(layout.glowEnd.y, layout.glowStart.y)
            XCTAssertLessThanOrEqual(layout.glowSize.width, 880)
            XCTAssertLessThanOrEqual(layout.glowSize.height, 880)
            XCTAssertLessThanOrEqual(layout.snowLifetime, 17)
        }
    }

    func testMonochromeAccentsDoNotDisappearOnMatchingBackgrounds() {
        let teal: UInt32 = 0x298f8b
        XCTAssertNotEqual(AstroWallpaperEffectLayout.glowRGB(accent: teal, surfaceIsDark: true, surfaceRGB: teal), teal)
        XCTAssertNotEqual(AstroWallpaperEffectLayout.glowRGB(accent: 0x8899aa, surfaceIsDark: false, surfaceRGB: 0x8190a4), 0x8899aa)
        XCTAssertNotEqual(AstroWallpaperEffectLayout.glowRGB(accent: 0x000000, surfaceIsDark: true), 0x000000)
        XCTAssertNotEqual(AstroWallpaperEffectLayout.glowRGB(accent: 0xffffff, surfaceIsDark: false), 0xffffff)
        XCTAssertEqual(AstroWallpaperEffectLayout.glowRGB(accent: 0x083b75, surfaceIsDark: false), 0x083b75)
        XCTAssertEqual(AstroWallpaperEffectLayout.glowRGB(accent: 0xb7d2ef, surfaceIsDark: true), 0xb7d2ef)
    }
}
