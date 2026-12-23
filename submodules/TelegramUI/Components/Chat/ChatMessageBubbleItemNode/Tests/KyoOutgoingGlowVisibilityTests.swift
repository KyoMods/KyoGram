import XCTest
import UIKit
import AsyncDisplayKit
import ChatMessageBackground
import ContextUI
import Display
@testable import ChatMessageBubbleItemNode

final class KyoOutgoingGlowVisibilityTests: XCTestCase {
    @MainActor
    func testSendFlightLandingRestoresExistingHaloWithoutAnotherLayout() throws {
        let row = ChatMessageBubbleItemNode(rotated: true)
        let source = row.mainContextSourceNode
        let image = try XCTUnwrap(ChatMessageShadowNode.glowImage(type: .outgoing(.None), glow:
            ChatMessageShadowNode.Glow(color: .cyan, minCornerRadius: 5, maxCornerRadius: 16)))
        let frame = CGRect(x: 100, y: 4, width: 110, height: 45)
        row.updateAstroGlowImage(image, backgroundFrame: frame, animation: .None)
        let halo = try XCTUnwrap(source.contentNode.subnodes?.compactMap { $0 as? ASImageNode }.first { $0.image === image })
        let background = try XCTUnwrap(source.contentNode.subnodes?.first { $0 is ChatMessageBackground })
        XCTAssertFalse(halo.isHidden)
        let didExtract = try XCTUnwrap(source.isExtractedToContextPreviewUpdated)

        // Mirror AnimatingItemNode's text-send callbacks (there is no willUpdate callback).
        source.isExtractedToContextPreview = true
        didExtract(true)
        row.updateAstroGlowImage(image, backgroundFrame: frame, animation: .None)
        XCTAssertTrue(halo.isHidden)
        source.isExtractedToContextPreview = false
        didExtract(false)
        XCTAssertFalse(halo.isHidden, "The same outgoing row must recover without a new layout or chat reopen.")
        XCTAssertTrue(halo.supernode === source.contentNode)

        // Landing does not unhide a background hidden for the media viewer.
        source.isExtractedToContextPreview = true
        didExtract(true)
        background.isHidden = true
        source.isExtractedToContextPreview = false
        didExtract(false)
        XCTAssertTrue(halo.isHidden)
        row.updateHiddenMedia()
        XCTAssertFalse(halo.isHidden)

        // A setting disabled mid-flight must not be re-created by landing.
        source.isExtractedToContextPreview = true
        didExtract(true)
        row.updateAstroGlowImage(nil, backgroundFrame: frame, animation: .None)
        source.isExtractedToContextPreview = false
        didExtract(false)
        XCTAssertNil(halo.supernode)
    }
}
