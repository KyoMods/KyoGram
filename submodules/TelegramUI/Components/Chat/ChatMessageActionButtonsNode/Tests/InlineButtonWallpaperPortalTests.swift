import Display
import UIKit
import XCTest
@testable import WallpaperBackgroundNode

final class InlineButtonWallpaperPortalTests: XCTestCase {
    @MainActor
    func testWallpaperPortalFillsItsButtonWithoutAbsolutePositionUpdates() throws {
        guard let portal = PortalView(matchPosition: true) else {
            throw XCTSkip("This runtime does not provide wallpaper portals")
        }
        let node: WallpaperBubbleBackgroundNode = WallpaperBackgroundNodeImpl.BubbleBackgroundPortalNodeImpl(portalView: portal)
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        host.addSubview(node.view)

        // Same contract as inline keyboard plates: placement, then a resized
        // button on reuse. Scrolling must not shift the portal inside the plate.
        for frame in [
            CGRect(x: 12, y: 240, width: 132, height: 42),
            CGRect(x: 17, y: 100, width: 97, height: 42),
            CGRect(x: 17, y: 10, width: 97, height: 42)
        ] {
            node.frame = frame
            node.view.setNeedsLayout()
            node.view.layoutIfNeeded()
            XCTAssertEqual(portal.view.frame, CGRect(origin: .zero, size: frame.size))
        }
    }
}
