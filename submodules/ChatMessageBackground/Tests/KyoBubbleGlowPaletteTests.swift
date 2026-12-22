import TelegramCore
import WallpaperBackgroundNode
import XCTest

final class KyoBubbleGlowPaletteTests: XCTestCase {
    func testBubbleHaloDoesNotDisappearOnASecondGradientStop() {
        let accent: UInt32 = 0x298f8b
        let first: UInt32 = 0x121212
        func halo(_ colors: [UInt32]) -> UInt32 {
            let wallpaper = TelegramWallpaper.gradient(.init(id: nil, colors: colors, settings: WallpaperSettings()))
            return kyoWallpaperEffectPaletteInput(wallpaper: wallpaper, accent: accent, themeIsDark: true)
                .resolve(contentIsDark: nil).glowRGB
        }
        let ink = halo([first, accent])
        XCTAssertNotEqual(ink, accent)
        XCTAssertEqual(ink, halo([accent, first]))
        XCTAssertEqual(halo([first, first]), accent, "Keep the original accent where it is visible")
    }

    func testNightPhotoDimUsesActualImageAndNonPatternFileSettings() {
        let image = TelegramWallpaper.image([], WallpaperSettings(intensity: 100))
        guard case .file(var file) = TelegramWallpaper.emoticonWallpaper(emoticon: "🌙") else {
            return XCTFail("Expected a file wallpaper fixture")
        }
        file.isPattern = false
        file.settings = WallpaperSettings(intensity: 100)
        for wallpaper in [image, .file(file)] {
            let night = kyoWallpaperEffectPaletteInput(wallpaper: wallpaper, accent: 0, themeIsDark: true)
            XCTAssertTrue(night.resolve(contentIsDark: false).isDark)
            XCTAssertNotEqual(night.resolve(contentIsDark: false).glowRGB, 0)
            let day = kyoWallpaperEffectPaletteInput(wallpaper: wallpaper, accent: 0, themeIsDark: false)
            XCTAssertFalse(day.resolve(contentIsDark: false).isDark)
        }
    }

    func testBubbleHaloUsesTheDisplayedPatternIntensity() {
        guard case .file(var pattern) = TelegramWallpaper.emoticonWallpaper(emoticon: "🌙") else {
            return XCTFail("Expected a file wallpaper fixture")
        }
        pattern.isPattern = true
        pattern.settings = WallpaperSettings(colors: [0xffffff], intensity: -10)
        let ink: UInt32 = 0x1a1a1a // white at 10% over black
        let inverted = kyoWallpaperEffectPaletteInput(wallpaper: .file(pattern), accent: ink, themeIsDark: false)
            .resolve(contentIsDark: nil)
        XCTAssertTrue(inverted.isDark)
        XCTAssertNotEqual(inverted.glowRGB, ink)
        pattern.settings.intensity = 10
        let light = kyoWallpaperEffectPaletteInput(wallpaper: .file(pattern), accent: ink, themeIsDark: false)
            .resolve(contentIsDark: nil)
        XCTAssertFalse(light.isDark)
        XCTAssertEqual(light.glowRGB, ink)
    }
}
