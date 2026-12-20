import AstroSettings
import Display
import TelegramCore
import TelegramPresentationData
import TelegramUIPreferences
import UIKit
import XCTest

/// Exercise the app's two-stage transform and native per-chat replacement,
/// not a copy of the color/precedence rules.
final class AstroDetailedThemeRendererTests: XCTestCase {
    func testNativeIdentityAndExplicitChatOverride() throws {
        let data = defaultPresentationData()
        let settings = PresentationThemeSettings.defaultSettings
        let reference = settings.theme
        let plain = AstroAppearancePresentation(options: AstroAppearanceOptions()).transform
        XCTAssertTrue(plain.presentation(data, reference, settings) === data)

        for preset: AstroAppearancePalettePreset in [.iMessage, .chatGPT] {
            let transform = AstroAppearancePresentation(options: AstroAppearanceOptions(preset: preset)).transform
            XCTAssertEqual(transform.settings(settings).theme, reference)
            let installed = PresentationThemeReference.local(PresentationLocalTheme(title: "Offline fixture", resource: LocalFileMediaResource(fileId: 7), resolvedWallpaper: nil))
            XCTAssertTrue(transform.presentation(data, installed, settings) === data)
            for dark in [false, true] {
                let base = dark ? data.withUpdated(theme: defaultDarkPresentationTheme) : data
                let effective: PresentationThemeReference = dark ? .builtin(.night) : reference
                let styled = transform.presentation(base, effective, settings)
                let palette = try XCTUnwrap(preset.detailedTheme(dark: dark))
                XCTAssertEqual(styled.theme.chat.conversationStyle, preset == .iMessage ? .messages : .assistant)
                XCTAssertEqual(styled.theme.chat.roundedMessageBackgrounds, preset == .chatGPT)
                XCTAssertEqual(styled.theme.chat.message.incoming.primaryTextColor, UIColor(rgb: palette.incomingText))
                XCTAssertEqual(styled.theme.chat.message.outgoing.bubble.withoutWallpaper.fill.first, UIColor(rgb: palette.outgoingFill))
                XCTAssertEqual(styled.chatBubbleCorners.mainRadius, CGFloat(palette.corners.main))
                XCTAssertEqual(styled.chatFontSize, base.chatFontSize)
                XCTAssertEqual(styled.theme.rootController.navigationBar.blurredBackgroundColor.cgColor.alpha,
                               base.theme.rootController.navigationBar.blurredBackgroundColor.cgColor.alpha)
                XCTAssertEqual(styled.theme.chat.inputPanel.panelBackgroundColor.cgColor.alpha,
                               base.theme.chat.inputPanel.panelBackgroundColor.cgColor.alpha)
                XCTAssertEqual(styled.withUpdated(theme: base.theme).chatBubbleCorners, base.chatBubbleCorners)
            }
        }
    }

    func testExplicitPillHasNoTailAndKeepsBubblelessAndTypographySettings() {
        var settings = PresentationThemeSettings.defaultSettings
        settings.chatBubbleSettings.serifMessageFont = true
        let transform = AstroAppearancePresentation(options: AstroAppearanceOptions(bubbleShape: .rounded)).transform
        let input = defaultPresentationData().withChatBubbleCorners(PresentationChatBubbleCorners(settings: settings.chatBubbleSettings))
        let pill = transform.presentation(input, settings.theme, settings)
        XCTAssertTrue(pill.theme.chat.roundedMessageBackgrounds)
        XCTAssertFalse(pill.chatBubbleCorners.hasTails)
        XCTAssertFalse(pill.chatBubbleCorners.mergeBubbleCorners)
        XCTAssertEqual(pill.chatBubbleCorners.mainRadius, 20.0)
        XCTAssertEqual(pill.chatBubbleCorners.auxiliaryRadius, 20.0)
        XCTAssertTrue(pill.chatBubbleCorners.serifMessageText)
        settings.chatBubbleSettings.bubbleMode = false
        let result = transform.settings(settings)
        XCTAssertFalse(result.chatBubbleSettings.bubbleMode)
        XCTAssertTrue(result.chatBubbleSettings.serifMessageFont)
    }

    func testExplicitWallpaperAndManualShapeTakePriority() throws {
        var settings = PresentationThemeSettings.defaultSettings
        let ref = settings.theme
        let wallpaper = TelegramWallpaper.color(0x875394)
        settings.themeSpecificChatWallpapers[ref.index] = wallpaper
        let saved = defaultPresentationData().withUpdated(chatWallpaper: wallpaper)
        let transform = AstroAppearancePresentation(options: AstroAppearanceOptions(preset: .chatGPT, accent: .teal, bubbleShape: .compact)).transform
        let unchangedSettings = transform.settings(settings)
        XCTAssertEqual(unchangedSettings.themeSpecificChatWallpapers[ref.index], wallpaper)
        let styled = transform.presentation(saved, ref, unchangedSettings)
        XCTAssertEqual(styled.chatWallpaper, wallpaper)
        XCTAssertFalse(styled.theme.chat.roundedMessageBackgrounds)
        XCTAssertEqual(styled.chatBubbleCorners.mainRadius, 8)
        XCTAssertEqual(styled.theme.chat.inputPanel.panelControlAccentColor, UIColor(rgb: try XCTUnwrap(AstroAppearanceAccent.teal.color(dark: false))))
    }
}
