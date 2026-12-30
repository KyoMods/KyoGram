import Foundation
import XCTest
import KyoSettings

final class KyoWallpaperEffectLayoutTests: XCTestCase {
    func testGlowResumesOnTheSameLegAfterSystemPausesMotion() {
        let duration = KyoWallpaperGlowClock.driftDuration
        var clock = KyoWallpaperGlowClock()
        let start: TimeInterval = 50
        XCTAssertEqual(clock.animationBeginTime(at: start), start)
        let phaseOnReturnLeg = duration * 1.5
        // Two prior round trips plus a point on the *return* leg, not the outward one.
        clock.pause(at: start + duration * 4 + phaseOnReturnLeg)
        clock.pause(at: 99)
        let resumed: TimeInterval = 200
        XCTAssertEqual(resumed - clock.animationBeginTime(at: resumed), phaseOnReturnLeg, accuracy: 0.001)
        XCTAssertEqual(clock.animationBeginTime(at: resumed + 1), resumed - phaseOnReturnLeg, accuracy: 0.001)
        // A system power/animation toggle may happen repeatedly during one chat.
        clock.pause(at: resumed + 1)
        XCTAssertEqual(300 - clock.animationBeginTime(at: 300), phaseOnReturnLeg + 1, accuracy: 0.001)
    }

    func testGlowThatStartedStaticDoesNotCountStaticTimeAsMotion() {
        var clock = KyoWallpaperGlowClock()
        clock.pause(at: 100)
        XCTAssertEqual(clock.animationBeginTime(at: 150), 150)
    }

    func testPinnedHeaderAndRotationDoNotRestartTheWallpaperSweep() throws {
        let portrait = try XCTUnwrap(KyoWallpaperEffectLayout(size: CGSize(width: 390, height: 844), visibleTop: 94))
        let pinned = try XCTUnwrap(KyoWallpaperEffectLayout(size: portrait.size, visibleTop: 172))
        let landscape = try XCTUnwrap(KyoWallpaperEffectLayout(size: CGSize(width: 844, height: 390), visibleTop: 70))
        var playback = KyoWallpaperGlowPlayback()
        let start = playback.update(layout: portrait, mode: .animated, time: 20, presentedPosition: nil)
        XCTAssertEqual(start.animationBeginTime, 20)
        let resized = playback.update(layout: pinned, mode: .animated, time: 28, presentedPosition: nil)
        XCTAssertEqual(resized.animationBeginTime, start.animationBeginTime) // already on the return leg

        func sample(_ layout: KyoWallpaperEffectLayout) -> CGPoint {
            let start = layout.glowStart, end = layout.glowEnd
            return CGPoint(x: start.x + 0.75 * (end.x - start.x), y: start.y + 0.75 * (end.y - start.y))
        }
        let paused = playback.update(layout: pinned, mode: .still, time: 29, presentedPosition: sample(pinned))
        XCTAssertNil(paused.animationBeginTime)
        XCTAssertEqual(paused.position.x, sample(pinned).x, accuracy: 0.001)
        let rotated = playback.update(layout: landscape, mode: .still, time: 71, presentedPosition: nil)
        XCTAssertNil(rotated.animationBeginTime)
        XCTAssertEqual(rotated.position.x, sample(landscape).x, accuracy: 0.001)
        XCTAssertEqual(rotated.position.y, sample(landscape).y, accuracy: 0.001)
        let resumed = playback.update(layout: landscape, mode: .animated, time: 100, presentedPosition: nil)
        XCTAssertEqual(resumed.animationBeginTime, 91)
    }

    func testOrdinaryChatLampsClearNativeWallpaperOverlay() throws {
        let size = CGSize(width: 390, height: 844)
        // The top edge-effect view ends 34pt below the rotated list's top inset.
        // The pinned panel contributes to that list inset and has its own bounds.
        for (header, edgeEnd) in [(91.0, 125.0), (139.0, 181.0)] as [(CGFloat, CGFloat)] {
            let frame = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(
                size: size, visibleTop: header, visibleBottom: 499, topWallpaperOverlayBottom: edgeEnd))
            let metrics = try XCTUnwrap(KyoWallpaperEffectLayout(size: size, visibleTop: frame.minY))
            XCTAssertGreaterThan(metrics.garlandY, edgeEnd)
            XCTAssertEqual(frame.maxY, 499)
        }
    }

    func testGarlandKeepsMinimumStripAndOverlaysWithoutAnEdgeDoNotMove() throws {
        let size = CGSize(width: 390, height: 844)
        let edgeBottom: CGFloat = 125
        let tiny = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(
            size: size, visibleTop: 91, visibleBottom: 126, topWallpaperOverlayBottom: edgeBottom))
        XCTAssertEqual(tiny, CGRect(x: 0, y: 94, width: 390, height: 32))
        XCTAssertNil(KyoWallpaperEffectLayout.ornamentViewport(
            size: size, visibleTop: 91, visibleBottom: 122, topWallpaperOverlayBottom: edgeBottom))
        for edge: CGFloat? in [nil, 60, .nan] {
            let frame = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(
                size: size, visibleTop: 91, visibleBottom: 499, topWallpaperOverlayBottom: edge))
            XCTAssertEqual(frame, CGRect(x: 0, y: 91, width: 390, height: 408))
        }
    }

    func testWinterVisibilityTruthTable() {
        // A disabled, covered or critically constrained chat must not build decoration.
        // Reduce Motion / power saving stops motion, not the user's static garland.
        for enabled in [false, true] {
            for visible in [false, true] {
                for still in [false, true] {
                    for critical in [false, true] {
                        let expected: KyoWinterPresentation
                        if !enabled || !visible || critical {
                            expected = .hidden
                        } else {
                            expected = still ? .still : .animated
                        }
                        XCTAssertEqual(
                            KyoWallpaperEffectLayout.winterPresentation(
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
                            let expected: KyoWallpaperEffectPresentation
                            if !enabled || !active || suppressTint || critical { expected = .hidden }
                            else { expected = still ? .still : .animated }
                            XCTAssertEqual(KyoWallpaperEffectLayout.glowPresentation(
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
        let ink = KyoWallpaperEffectLayout.glowRGB(accent: accent, surfaceIsDark: true, surfaceColors: colors)
        XCTAssertNotEqual(ink, accent)
        for stop in colors {
            XCTAssertTrue([0, 8, 16].contains { shift in
                abs(Int((ink >> shift) & 255) - Int((stop >> shift) & 255)) >= 64
            })
        }
        XCTAssertEqual(ink, KyoWallpaperEffectLayout.glowRGB(accent: accent, surfaceIsDark: true, surfaceColors: colors.reversed()))
        XCTAssertEqual(accent, KyoWallpaperEffectLayout.glowRGB(accent: accent, surfaceIsDark: true, surfaceColors: [0x121212, 0x393529]))
    }

    func testBubbleGlowAvoidsInteriorColorsOfTwoStopWallpaper() {
        let stops: [UInt32] = [0x000000, 0xffffff]
        func ink(_ stops: [UInt32], accent: UInt32) -> UInt32 {
            KyoWallpaperEffectPalette.Input(accent: accent, themeIsDark: true, surfaceColors: stops)
                .resolve(contentIsDark: nil).glowRGB
        }
        // Neither the midpoint nor this off-center gray is a declared stop.
        for accent: UInt32 in [0x808080, 0x585858] {
            let color = ink(stops, accent: accent)
            XCTAssertEqual(color, ink(stops.reversed(), accent: accent))
            let channels = [16, 8, 0].map { Int((color >> $0) & 255) }
            let closest = (0 ... 255).map { gray in channels.map { abs($0 - gray) }.max()! }.min()!
            XCTAssertGreaterThanOrEqual(closest, 64, "The rim must remain distinct anywhere along the ramp")
        }
        XCTAssertEqual(ink(stops, accent: 0x1062ce), 0x1062ce, "Preserve a distinguishable accent")
    }

    func testPhotoMetadataRecolorsGlowWithoutChangingThemeOrLayout() {
        let photo = KyoWallpaperEffectPalette.Input(accent: 0xeeeeee, themeIsDark: false, surfaceColors: [])
        let beforeDownload = photo.resolve(contentIsDark: nil)
        let darkPhoto = photo.resolve(contentIsDark: true)
        XCTAssertFalse(beforeDownload.isDark)
        XCTAssertTrue(darkPhoto.isDark)
        XCTAssertNotEqual(beforeDownload.glowRGB, darkPhoto.glowRGB)
        XCTAssertEqual(photo.resolve(contentIsDark: false), beforeDownload)
    }

    func testUniformPhotoAndMatchingAccentDoNotCompositeToAnInvisibleGlow() {
        let photo: UInt32 = 0x6699aa
        let input = KyoWallpaperEffectPalette.Input(accent: photo, themeIsDark: false, surfaceColors: [])
        let prior = input.resolve(contentIsDark: true, photoBrightness: 0.548)
        XCTAssertEqual(prior.glowRGB, photo, "No representative color for an undecoded or varied photo")
        let visible = input.resolve(contentIsDark: true, photoBrightness: 0.548, flatPhotoRGB: photo)
        let channelDelta = [0, 8, 16].map { shift in
            abs(Int((visible.glowRGB >> shift) & 255) - Int((photo >> shift) & 255))
        }.max()!
        // The dark-wallpaper radial center (39% opacity) must change a visible channel.
        XCTAssertGreaterThanOrEqual(Double(channelDelta) * 0.39, 20)
        XCTAssertTrue(visible.isDark, "Keep snow and the rest of the palette unchanged")

        let colored = KyoWallpaperEffectPalette.Input(accent: photo, themeIsDark: false, surfaceColors: [0xffffff])
        XCTAssertEqual(colored.resolve(contentIsDark: false, flatPhotoRGB: photo),
                       colored.resolve(contentIsDark: false), "A stale photo sample cannot replace declared colors")
    }

    func testUniformPhotoMatchingTheAccentOnlyAfterDimming() {
        let accent: UInt32 = 0x999999 // white at 60%, above the existing dark-photo threshold
        let input = KyoWallpaperEffectPalette.Input(accent: accent, themeIsDark: true, surfaceColors: [], photoDimOpacity: 0.40)
        XCTAssertEqual(input.resolve(contentIsDark: false, photoBrightness: 1.0).glowRGB, accent)
        XCTAssertNotEqual(input.resolve(contentIsDark: false, photoBrightness: 1.0, flatPhotoRGB: 0xffffff).glowRGB, accent)
    }

    func testBrightPhotoCanBecomeDarkAfterNightDimming() {
        let dimmed = KyoWallpaperEffectPalette.Input(accent: 0, themeIsDark: true, surfaceColors: [], photoDimOpacity: 0.30)
        // Both photos have light source pixels; only the 70% sample crosses the threshold.
        let darker = dimmed.resolve(contentIsDark: false, photoBrightness: 0.70)
        XCTAssertTrue(darker.isDark)
        XCTAssertNotEqual(darker.glowRGB, 0)
        XCTAssertFalse(dimmed.resolve(contentIsDark: false, photoBrightness: 0.90).isDark)
        let undimmed = KyoWallpaperEffectPalette.Input(accent: 0, themeIsDark: true, surfaceColors: [])
        XCTAssertFalse(undimmed.resolve(contentIsDark: false, photoBrightness: 0.70).isDark)
    }

    func testOpaquePhotoDimStaysDarkBeforeAndAfterLightPhotoMetadataArrives() {
        let input = KyoWallpaperEffectPalette.Input(accent: 0, themeIsDark: true, surfaceColors: [], photoDimOpacity: 1)
        let waiting = input.resolve(contentIsDark: nil)
        let delivered = input.resolve(contentIsDark: false, photoBrightness: 1)
        XCTAssertTrue(delivered.isDark)
        XCTAssertNotEqual(delivered.glowRGB, 0)
        XCTAssertEqual(delivered, waiting)
        XCTAssertEqual(delivered, input.resolve(contentIsDark: false))
    }

    func testSolidAndGradientUseCurrentStopsNotTheLastPhotoStats() {
        for colors: [UInt32] in [[0x232323], [0x232323, 0x4c1021]] {
            let palette = KyoWallpaperEffectPalette.Input(accent: 0xffffff, themeIsDark: false, surfaceColors: colors)
            XCTAssertTrue(palette.resolve(contentIsDark: false).isDark)
            XCTAssertEqual(palette.resolve(contentIsDark: false), palette.resolve(contentIsDark: nil))
        }
    }

    func testInvertedPatternUsesTheDisplayedDarkBase() {
        let colors: [UInt32] = [0xffffff, 0xffc080]
        let displayed = KyoWallpaperEffectPalette.displayedPatternStops(colors, intensity: -50)
        XCTAssertEqual(displayed, [0x808080, 0x806040])
        let actual = KyoWallpaperEffectPalette.Input(accent: 0xe9fafa, themeIsDark: false, surfaceColors: displayed)
        XCTAssertTrue(actual.resolve(contentIsDark: false).isDark)
        let normal = KyoWallpaperEffectPalette.displayedPatternStops(colors, intensity: 50)
        XCTAssertEqual(normal, colors)
        XCTAssertEqual(KyoWallpaperEffectPalette.displayedPatternStops(colors, intensity: nil), colors)
        XCTAssertEqual(KyoWallpaperEffectPalette.displayedPatternStops(colors, intensity: .min), colors)
    }

    func testProductionSettingsTogglePublishesBothDecorationChanges() {
        let preferences = KyoChatEffectsPreferences.shared
        let accountId = Int64.random(in: 1...Int64.max)
        defer {
            for option: KyoChatEffect in [.wallpaperGlow, .winterWallpaper] {
                UserDefaults.standard.removeObject(forKey: "KyoGram.chatEffects.\(accountId).\(option.rawValue)")
            }
        }
        let changed = expectation(description: "open chat gets both effects enabled then disabled")
        changed.expectedFulfillmentCount = 4
        let observer = NotificationCenter.default.addObserver(
            forName: KyoChatEffectsPreferences.didChange, object: nil, queue: nil
        ) { _ in
            changed.fulfill()
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        for option: KyoChatEffect in [.wallpaperGlow, .winterWallpaper] {
            preferences.setEnabled(option, enabled: true, accountId: accountId)
            XCTAssertTrue(preferences.isEnabled(option, accountId: accountId))
            preferences.setEnabled(option, enabled: false, accountId: accountId)
            XCTAssertFalse(preferences.isEnabled(option, accountId: accountId))
        }
        wait(for: [changed], timeout: 1)
    }

    func testSeasonalOverlayOnlyCoversTheVisiblePartOfTheHistory() throws {
        let size = CGSize(width: 390, height: 844)
        let full = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(size: size, visibleTop: 94, visibleBottom: 790))
        let pinned = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(size: size, visibleTop: 182, visibleBottom: 790))
        let keyboard = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(size: size, visibleTop: 182, visibleBottom: 440))
        XCTAssertEqual(full, CGRect(x: 0, y: 94, width: 390, height: 696))
        XCTAssertEqual(pinned.minY, 182)
        XCTAssertEqual(keyboard.minY, pinned.minY)
        XCTAssertEqual(keyboard.maxY, 440)
        XCTAssertNil(KyoWallpaperEffectLayout.ornamentViewport(size: size, visibleTop: 182, visibleBottom: 190))
        XCTAssertNil(KyoWallpaperEffectLayout.ornamentViewport(size: size, visibleTop: 182, visibleBottom: .infinity))
        XCTAssertEqual(KyoWallpaperEffectLayout.ornamentViewport(size: size, visibleTop: -8, visibleBottom: 900)?.size, size)
    }

    func testStillSnowRemainsVisibleAtBothEdgesAboveTheKeyboard() throws {
        let size = CGSize(width: 390, height: 844)
        let layout = try XCTUnwrap(KyoWallpaperEffectLayout(size: size, visibleTop: 182))
        let viewport = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(
            size: size, visibleTop: 182, visibleBottom: 214))
        let visible = layout.stillSnowFrames.filter { viewport.contains($0) }
        XCTAssertTrue(visible.contains { $0.maxX < viewport.width / 4 })
        XCTAssertTrue(visible.contains { $0.minX > viewport.width * 3 / 4 })
    }

    func testAllStillFlakesFitTheWallpaperAtCompactAndTabletSizes() throws {
        for (size, top): (CGSize, CGFloat) in [
            (CGSize(width: 64, height: 120), 88), (CGSize(width: 1024, height: 1366), 182)
        ] {
            let layout = try XCTUnwrap(KyoWallpaperEffectLayout(size: size, visibleTop: top))
            let viewport = try XCTUnwrap(KyoWallpaperEffectLayout.ornamentViewport(
                size: size, visibleTop: top, visibleBottom: size.height))
            XCTAssertEqual(layout.stillSnowFrames.count, 20)
            XCTAssertTrue(layout.stillSnowFrames.allSatisfy { viewport.contains($0) })
        }
    }

    func testSnowIsMoreVisibleOnLightBackgroundWithoutHidingTheText() {
        let light = KyoWallpaperEffectLayout.snowCenterOpacity(surfaceIsDark: false)
        let dark = KyoWallpaperEffectLayout.snowCenterOpacity(surfaceIsDark: true)
        XCTAssertGreaterThan(light, dark)
        XCTAssertLessThan(light, 0.5)
    }

    func testGarlandAndSnowStartBelowPinnedHeader() throws {
        for top: CGFloat in [0, 94, 185, 287] {
            let layout = try XCTUnwrap(KyoWallpaperEffectLayout(size: CGSize(width: 390, height: 844), visibleTop: top))
            XCTAssertGreaterThan(layout.garlandY, top)
            XCTAssertGreaterThan(layout.emitterY, top)
            XCTAssertGreaterThan(layout.fallSpeed * CGFloat(layout.snowLifetime), layout.size.height - layout.emitterY)
        }
    }

    func testEmptyOrCoveredLayoutDoesNotCreateAnEmitter() {
        for (size, top): (CGSize, CGFloat) in [(.zero, 0), (CGSize(width: 390, height: 844), 826), (CGSize(width: 300, height: CGFloat.nan), 0), (CGSize(width: 300, height: 600), .infinity)] {
            XCTAssertNil(KyoWallpaperEffectLayout(size: size, visibleTop: top))
        }
    }

    func testGlowActuallyTravelsAcrossChatAndStaysBoundedOnTablet() throws {
        for size in [CGSize(width: 375, height: 812), CGSize(width: 1280, height: 900)] {
            let layout = try XCTUnwrap(KyoWallpaperEffectLayout(size: size, visibleTop: 94))
            XCTAssertGreaterThan(layout.glowEnd.x - layout.glowStart.x, size.width * 0.5)
            XCTAssertGreaterThan(layout.glowEnd.y, layout.glowStart.y)
            XCTAssertLessThanOrEqual(layout.glowSize.width, 880)
            XCTAssertLessThanOrEqual(layout.glowSize.height, 880)
            XCTAssertLessThanOrEqual(layout.snowLifetime, 17)
        }
    }

    func testMonochromeAccentsDoNotDisappearOnMatchingBackgrounds() {
        let teal: UInt32 = 0x298f8b
        XCTAssertNotEqual(KyoWallpaperEffectLayout.glowRGB(accent: teal, surfaceIsDark: true, surfaceRGB: teal), teal)
        XCTAssertNotEqual(KyoWallpaperEffectLayout.glowRGB(accent: 0x8899aa, surfaceIsDark: false, surfaceRGB: 0x8190a4), 0x8899aa)
        XCTAssertNotEqual(KyoWallpaperEffectLayout.glowRGB(accent: 0x000000, surfaceIsDark: true), 0x000000)
        XCTAssertNotEqual(KyoWallpaperEffectLayout.glowRGB(accent: 0xffffff, surfaceIsDark: false), 0xffffff)
        XCTAssertEqual(KyoWallpaperEffectLayout.glowRGB(accent: 0x083b75, surfaceIsDark: false), 0x083b75)
        XCTAssertEqual(KyoWallpaperEffectLayout.glowRGB(accent: 0xb7d2ef, surfaceIsDark: true), 0xb7d2ef)
    }

    func testPhotoDimOpacityIsClampedWhenDeterminingSurfaceDarkness() {
        let input = KyoWallpaperEffectPalette.Input(accent: 0x3366ff, themeIsDark: false, surfaceColors: [], photoDimOpacity: 1.5)
        XCTAssertTrue(input.resolve(contentIsDark: false, photoBrightness: 1.0, flatPhotoRGB: 0xffffff).isDark)
        let negative = KyoWallpaperEffectPalette.Input(accent: 0x3366ff, themeIsDark: false, surfaceColors: [], photoDimOpacity: -0.5)
        XCTAssertFalse(negative.resolve(contentIsDark: false, photoBrightness: 1.0, flatPhotoRGB: 0xffffff).isDark)
    }
}
