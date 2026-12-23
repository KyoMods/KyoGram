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
    override func setUpWithError() throws {
        try super.setUpWithError()
        // Fail with the missing resource's name before the production loader force-unwraps it.
        _ = try XCTUnwrap(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en"), "Missing en.lproj/Localizable.strings in the theme test host")
        _ = try XCTUnwrap(Bundle.main.url(forResource: "PresentationStrings", withExtension: "data"), "Missing generated PresentationStrings.data in the theme test host")
    }

    func testCompactBubblePreferenceUpdatesAnOpenNativeChatWithoutReplacingItsTheme() {
        let baseline = defaultPresentationData()
        let settings = PresentationThemeSettings.defaultSettings
        let appearance = AstroAppearancePresentation(options: AstroAppearanceOptions(bubbleShape: .compact)).transform
        let selected = appearance.settings(settings)
        let updated = appearance.applying(
            to: baseline.withChatBubbleCorners(PresentationChatBubbleCorners(settings: selected.chatBubbleSettings)),
            settings: selected
        )
        XCTAssertTrue(updated.theme === baseline.theme)
        XCTAssertEqual(updated.chatWallpaper, baseline.chatWallpaper)
        XCTAssertEqual(updated.chatBubbleCorners.mainRadius, 8)
        XCTAssertTrue(updated.requiresChatAppearanceRefresh(comparedTo: baseline))
        XCTAssertTrue(baseline.requiresChatAppearanceRefresh(comparedTo: updated))
        XCTAssertFalse(updated.requiresChatAppearanceRefresh(comparedTo: updated))
    }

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
                XCTAssertTrue(styled.theme.chat.hasLocalPresetChrome)
                XCTAssertFalse(base.theme.chat.hasLocalPresetChrome)
                XCTAssertTrue(styled.theme.chat.withUpdated(roundedMessageBackgrounds: false).hasLocalPresetChrome)
                XCTAssertFalse(styled.withUpdated(theme: base.theme).theme.chat.hasLocalPresetChrome)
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

    func testPlainPageUsesItsOwnLightAndDarkThemeAndKeepsMessageContrast() throws {
        let data = defaultPresentationData()
        var settings = PresentationThemeSettings.defaultSettings
        settings.chatBubbleSettings.bubbleMode = false
        settings.chatBubbleSettings.serifMessageFont = true
        // The bubbles-on theme must not decide whether a plain-page preset is eligible.
        settings.theme = .local(PresentationLocalTheme(title: "Bubbles", resource: LocalFileMediaResource(fileId: 7), resolvedWallpaper: nil))
        settings.chatBubbleSettings.bubblelessTheme = .builtin(.neutral)
        settings.chatBubbleSettings.bubblelessAutomaticTheme = .builtin(.neutralNight)
        for dark in [false, true] {
            let native = bubblelessPresentationTheme(dark ? defaultDarkPresentationTheme : data.theme)
            let page = PresentationData(strings: data.strings, theme: native, autoNightModeTriggered: dark,
                chatWallpaper: bubblelessChatWallpaper(theme: native), chatFontSize: data.chatFontSize,
                chatBubbleCorners: PresentationChatBubbleCorners(settings: settings.chatBubbleSettings),
                listsFontSize: data.listsFontSize, dateTimeFormat: data.dateTimeFormat, nameDisplayOrder: data.nameDisplayOrder,
                nameSortOrder: data.nameSortOrder, reduceMotion: data.reduceMotion, largeEmoji: data.largeEmoji)
            for preset: AstroAppearancePalettePreset in [.iMessage, .chatGPT] {
                let options = AstroAppearanceOptions(preset: preset, bubbleShape: .rounded)
                let transform = AstroAppearancePresentation(options: options).transform
                let result = transform.applying(to: page, settings: settings)
                let colors = try XCTUnwrap(preset.detailedTheme(dark: dark))
                XCTAssertEqual(result.theme.rootController.navigationBar.buttonColor, UIColor(rgb: colors.accent))
                XCTAssertEqual(result.theme.chatList.itemBackgroundColor, UIColor(rgb: colors.wallpaper))
                XCTAssertEqual(result.theme.chat.inputPanel.inputTextColor, UIColor(rgb: colors.inputText))
                XCTAssertEqual(result.theme.chat.inputPanel.panelBackgroundColor.cgColor.alpha, native.chat.inputPanel.panelBackgroundColor.cgColor.alpha)
                XCTAssertEqual(result.theme.chat.conversationStyle, .native)
                XCTAssertTrue(result.theme.chat.hasLocalPresetChrome)
                let chat = result.theme.chat
                for flags in 0 ..< 8 {
                    let opacity = chat.localPresetGlassTintOpacity(
                        prefersClearGlass: flags & 1 != 0, reduceTransparency: flags & 2 != 0,
                        increaseContrast: flags & 4 != 0, isDark: dark
                    )
                    if flags == 0 {
                        let value = try XCTUnwrap(opacity)
                        XCTAssertGreaterThan(value, 0)
                        XCTAssertLessThan(value, 1)
                    } else {
                        XCTAssertNil(opacity)
                    }
                }
                XCTAssertNil(native.chat.localPresetGlassTintOpacity(
                    prefersClearGlass: false, reduceTransparency: false, increaseContrast: false, isDark: dark
                ))
                XCTAssertTrue(result.theme.chat.message === native.chat.message)
                XCTAssertTrue(result.theme.chat.serviceMessage === native.chat.serviceMessage)
                XCTAssertEqual(result.chatBubbleCorners, page.chatBubbleCorners)
                XCTAssertEqual(result.chatWallpaper, page.chatWallpaper)
                let contrast = AstroAppearancePresentation(options: options.resolved(increaseContrast: true)).transform
                XCTAssertTrue(contrast.applying(to: page, settings: settings) === page)
                var installed = settings
                if dark {
                    installed.chatBubbleSettings.bubblelessAutomaticTheme = settings.theme
                } else {
                    installed.chatBubbleSettings.bubblelessTheme = settings.theme
                }
                XCTAssertTrue(transform.applying(to: page, settings: installed) === page)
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
