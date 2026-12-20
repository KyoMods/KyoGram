import TelegramCore
import XCTest
@testable import ChatMessageActionButtonsNode

final class InlineButtonGlassPolicyTests: XCTestCase {
    func testOrdinaryBotKeyboardVersusServerAndSensitiveActions() {
        func allowed(_ action: ReplyMarkupButtonAction, color: ReplyMarkupButton.Style.Color? = nil, custom: Bool = false) -> Bool {
            let button = ReplyMarkupButton(title: "Example", titleWhenForwarded: nil, action: action, style: color.map { .init(color: $0, iconFileId: nil) })
            return astroAllowsInlineButtonGlass(button, hasCustomPresentation: custom)
        }
        XCTAssertTrue(allowed(.text))
        XCTAssertTrue(allowed(.copyText(payload: "hello")))
        XCTAssertTrue(allowed(.url("https://example.org/help")))
        XCTAssertFalse(allowed(.url("https://t.me/example_bot")))
        XCTAssertFalse(allowed(.text, color: .success))
        XCTAssertFalse(allowed(.text, custom: true))
        XCTAssertFalse(allowed(.payment))
        XCTAssertFalse(allowed(.requestPhone))
        XCTAssertFalse(allowed(.openWebApp))
        XCTAssertFalse(allowed(.disabled))
    }
}
