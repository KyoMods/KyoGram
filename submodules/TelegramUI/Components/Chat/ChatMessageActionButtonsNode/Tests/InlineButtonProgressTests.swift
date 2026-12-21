import SwiftSignalKit
import TelegramCore
import TextLoadingEffect
import UIKit
import XCTest
@testable import ChatMessageActionButtonsNode

final class InlineButtonProgressTests: XCTestCase {
    @MainActor
    func testRebindingStopsAnOldProgressSourceButResizingKeepsTheSameIndicator() throws {
        for isGlass in [false, true] {
            let node = ChatMessageActionButtonNode(isGlass: isGlass)
            let button = ReplyMarkupButton(title: "Copy", titleWhenForwarded: nil, action: .copyText(payload: "old"), style: nil)
            let edited = ReplyMarkupButton(title: button.title, titleWhenForwarded: nil, action: .copyText(payload: "new"), style: nil)
            let firstMessage = EngineMessage.Id(peerId: EnginePeer.Id(0), namespace: 0, id: 1)
            let nextMessage = EngineMessage.Id(peerId: firstMessage.peerId, namespace: firstMessage.namespace, id: 2)
            let originalFrame = CGRect(x: 0, y: 0, width: 100, height: 42)
            let wideFrame = CGRect(x: 0, y: 0, width: 260, height: 42)
            node.updateAction(button, customInfo: nil, messageId: firstMessage)
            node.updateLoadingEffectGeometry(frame: originalFrame, maskPath: UIBezierPath(roundedRect: originalFrame, cornerRadius: 12).cgPath)
            let firstProgress = ValuePromise<Bool>(true)
            node.pressed = { _, progress in progress.set(firstProgress.get()) }
            node.buttonPressed()
            self.drainProgressQueue()
            let original = try XCTUnwrap(self.shimmer(in: node.view))
            XCTAssertEqual(original.frame, originalFrame)

            node.updateAction(button, customInfo: nil, messageId: firstMessage)
            node.updateLoadingEffectGeometry(frame: wideFrame, maskPath: UIBezierPath(roundedRect: wideFrame, cornerRadius: 21).cgPath)
            XCTAssertTrue(original === self.shimmer(in: node.view))
            XCTAssertEqual(original.frame, wideFrame)

            // An edit can replace the action without changing its title or position.
            node.updateAction(edited, customInfo: nil, messageId: firstMessage)
            XCTAssertNil(self.shimmer(in: node.view))
            firstProgress.set(false)
            firstProgress.set(true)
            self.drainProgressQueue()
            XCTAssertNil(self.shimmer(in: node.view))

            let secondProgress = ValuePromise<Bool>(true)
            node.pressed = { _, progress in progress.set(secondProgress.get()) }
            node.buttonPressed()
            self.drainProgressQueue()
            let newIndicator = try XCTUnwrap(self.shimmer(in: node.view))
            XCTAssertFalse(original === newIndicator)
            XCTAssertEqual(newIndicator.frame, wideFrame)
            firstProgress.set(false)
            self.drainProgressQueue()
            XCTAssertTrue(newIndicator === self.shimmer(in: node.view))

            // Identical markup on another message must still start with no progress.
            node.updateAction(edited, customInfo: nil, messageId: nextMessage)
            XCTAssertNil(self.shimmer(in: node.view))
            secondProgress.set(false)
            secondProgress.set(true)
            self.drainProgressQueue()
            XCTAssertNil(self.shimmer(in: node.view))
        }
    }

    @MainActor
    func testARebindDuringThePressCallbackDoesNotAttachOldProgress() {
        let node = ChatMessageActionButtonNode(isGlass: false)
        let button = ReplyMarkupButton(title: "Copy", titleWhenForwarded: nil, action: .copyText(payload: "old"), style: nil)
        let first = EngineMessage.Id(peerId: EnginePeer.Id(0), namespace: 0, id: 1)
        let next = EngineMessage.Id(peerId: first.peerId, namespace: first.namespace, id: 2)
        node.updateAction(button, customInfo: nil, messageId: first)
        let frame = CGRect(x: 0, y: 0, width: 120, height: 42)
        node.updateLoadingEffectGeometry(frame: frame, maskPath: UIBezierPath(rect: frame).cgPath)
        node.pressed = { [weak node] _, progress in
            node?.updateAction(button, customInfo: nil, messageId: next)
            progress.set(.single(true))
        }
        node.buttonPressed()
        self.drainProgressQueue()
        XCTAssertNil(self.shimmer(in: node.view))
    }

    @MainActor
    private func shimmer(in view: UIView) -> TextLoadingEffectView? {
        if let shimmer = view as? TextLoadingEffectView { return shimmer }
        for subview in view.subviews {
            if let shimmer = self.shimmer(in: subview) { return shimmer }
        }
        return nil
    }

    @MainActor
    private func drainProgressQueue() {
        let delivered = expectation(description: "UI progress notifications delivered")
        DispatchQueue.main.async { delivered.fulfill() }
        wait(for: [delivered], timeout: 1)
    }
}
