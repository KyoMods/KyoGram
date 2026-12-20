import AstroSettings
import Foundation
import TelegramPresentationData
import XCTest

final class AstroDetailedThemeTests: XCTestCase {
    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ rgb: UInt32) -> Double {
            func component(_ shift: UInt32) -> Double {
                let v = Double((rgb >> shift) & 255) / 255.0
                return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * component(16) + 0.7152 * component(8) + 0.0722 * component(0)
        }
        let x = luminance(a), y = luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    func testReadabilityAcrossBothAppearancesAndSearchHighlight() throws {
        for preset: AstroAppearancePalettePreset in [.iMessage, .chatGPT] {
            for dark in [true, false] {
                let p = try XCTUnwrap(preset.detailedTheme(dark: dark))
                for incoming in [true, false] {
                    let feedback = p.bubbleFeedback(incoming: incoming)
                    let (fill, body, status, link) = incoming
                        ? (p.incomingFill, p.incomingText, p.incomingSecondary, p.incomingLink)
                        : (p.outgoingFill, p.outgoingText, p.outgoingSecondary, p.outgoingLink)
                    for fg in [body, status, link] {
                        for background in [fill, feedback.highlight] {
                            XCTAssertGreaterThanOrEqual(contrast(fg, background), 4.5, "\(preset) / dark:\(dark) / incoming:\(incoming)")
                        }
                    }
                    for role in [feedback.positive, feedback.negative] {
                        XCTAssertGreaterThanOrEqual(contrast(role, fill), 3)
                    }
                }
                for fg in [p.inputText, p.inputPlaceholder] {
                    XCTAssertGreaterThanOrEqual(contrast(fg, p.inputFill), 4.5)
                }
                XCTAssertGreaterThanOrEqual(contrast(p.inputStroke, p.inputFill), 3)
                for accent in AstroAppearanceAccent.allCases {
                    XCTAssertGreaterThanOrEqual(contrast(accent.color(dark: dark) ?? p.accent, dark ? 0x000000 : 0xFFFFFF), 4.5)
                }
            }
        }
    }

    func testLayoutFitsAndKeepsDistinctDirections() throws {
        XCTAssertNil(PresentationConversationStyle.native.textLayout(incoming: true, width: 393))
        for width in [CGFloat(0), 120, 239] {
            for style in [PresentationConversationStyle.messages, .assistant] {
                XCTAssertNil(style.textLayout(incoming: true, width: width))
            }
        }
        for width in [CGFloat(240), 320, 393, 768, 1366] {
            let messages = try XCTUnwrap(PresentationConversationStyle.messages.textLayout(incoming: true, width: width))
            let received = try XCTUnwrap(PresentationConversationStyle.assistant.textLayout(incoming: true, width: width))
            let sent = try XCTUnwrap(PresentationConversationStyle.assistant.textLayout(incoming: false, width: width))
            let messagesSent = try XCTUnwrap(PresentationConversationStyle.messages.textLayout(incoming: false, width: width))
            XCTAssertEqual(messages.maximumWidth, messagesSent.maximumWidth)
            XCTAssertLessThan(sent.maximumWidth, received.maximumWidth)
            XCTAssertLessThan(received.textHorizontalInset, sent.textHorizontalInset)
            XCTAssertLessThan(messages.turnSpacing, received.turnSpacing)
            for layout in [messages, received, sent] {
                XCTAssertLessThanOrEqual(layout.maximumWidth, width)
                XCTAssertGreaterThan(layout.maximumWidth - 3 * layout.edgeInset - 2 * layout.textHorizontalInset, 110)
                XCTAssertLessThan(layout.joinedSpacing, layout.turnSpacing)
            }
        }
    }

    func testStoredOptionsAreProfileScopedAndContrastIsReversible() throws {
        let suite = "KyoGram.detailedThemeTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AstroAppearancePreferences(defaults: defaults)
        let legacy = Data(#"{"preset":"graphite","accent":"teal","bubbleShape":"balanced","senderColors":"neutral"}"#.utf8)
        let standard = try JSONDecoder().decode(AstroAppearanceOptions.self, from: legacy)
        store.setOptions(standard)
        store.selectProfile(.home)
        for preset: AstroAppearancePalettePreset in [.iMessage, .chatGPT] {
            let before = store.options
            // A preview reads both variants without mutating the profile.
            XCTAssertNotEqual(preset.detailedTheme(dark: false), preset.detailedTheme(dark: true))
            XCTAssertEqual(store.options, before)
            var selected = before
            selected.preset = preset
            store.setOptions(selected)
            XCTAssertEqual(AstroAppearancePreferences(defaults: defaults).options, selected)
            XCTAssertEqual(store.options.resolved(increaseContrast: true), AstroAppearanceOptions())
            XCTAssertEqual(store.options.resolved(increaseContrast: false), selected)
            XCTAssertEqual(store.options.accent, before.accent)
            XCTAssertEqual(store.options.bubbleShape, before.bubbleShape)
            XCTAssertEqual(store.options.senderColors, before.senderColors)
        }
        store.selectProfile(.standard)
        XCTAssertEqual(store.options, standard)
        XCTAssertNil(store.options.preset.detailedTheme(dark: false))
        XCTAssertNil(AstroAppearancePalettePreset.native.detailedTheme(dark: true))
    }
}
