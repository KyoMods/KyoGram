import AsyncDisplayKit
import Display
import SwiftSignalKit
import TelegramCore
import UIKit
import XCTest
@testable import ChatMessageActionButtonsNode

final class InlineButtonAvailabilityTests: XCTestCase {
    @MainActor
    func testUnavailableButtonRefusesAccessibilityActivationAndCanBeReused() throws {
        for isGlass in [false, true] {
            let node = ChatMessageActionButtonNode(isGlass: isGlass)
            let messageId = EngineMessage.Id(peerId: EnginePeer.Id(0), namespace: 0, id: 1)
            var pressCount = 0
            node.pressed = { _, _ in pressCount += 1 }
            let unavailable = ReplyMarkupButton(title: "Unavailable", titleWhenForwarded: nil, action: .disabled, style: nil)
            // Apply this before loading the view, as happens during offscreen layout.
            node.updateAction(unavailable, customInfo: nil, messageId: messageId)
            let input = try XCTUnwrap(node.view.subviews.compactMap { $0 as? HighlightTrackingButton }.first)
            let accessibility = try XCTUnwrap(node.subnodes?.compactMap { $0 as? AccessibilityAreaNode }.first)
            XCTAssertFalse(input.isEnabled)
            XCTAssertTrue(accessibility.accessibilityTraits.contains(.notEnabled))
            XCTAssertFalse(accessibility.accessibilityActivate())
            // The component target is a hostless XCTest; UIControl.sendActions dispatches through
            // UIApplication, which is not the host here. Verify the actual touch target/action,
            // then call the same entry point (also verifying its own disabled-state guard).
            XCTAssertEqual(input.actions(forTarget: node, forControlEvent: .touchUpInside),
                           [NSStringFromSelector(#selector(ChatMessageActionButtonNode.buttonPressed))])
            node.buttonPressed()
            XCTAssertEqual(pressCount, 0)

            let ordinary = ReplyMarkupButton(title: "Choose", titleWhenForwarded: nil, action: .text, style: nil)
            node.updateAction(ordinary, customInfo: nil, messageId: messageId)
            XCTAssertTrue(input.isEnabled)
            XCTAssertFalse(accessibility.accessibilityTraits.contains(.notEnabled))
            XCTAssertTrue(accessibility.accessibilityActivate())
            XCTAssertEqual(pressCount, 1)
            node.buttonPressed()
            XCTAssertEqual(pressCount, 2)

            node.updateAction(ordinary, customInfo: .init(isEnabled: false, icon: nil), messageId: messageId)
            XCTAssertFalse(input.isEnabled)
            XCTAssertTrue(accessibility.accessibilityTraits.contains(.notEnabled))
            XCTAssertFalse(accessibility.accessibilityActivate())
            node.buttonPressed()
            XCTAssertEqual(pressCount, 2)
        }
    }
}
