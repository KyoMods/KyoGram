import XCTest
import UIKit
import Display
@testable import ChatMessageBackground

final class TextBubbleGlassTests: XCTestCase {
    @MainActor
    func testOnlyVisibleStockFillIsCopiedIntoAnimatedTransitions() throws {
        let type = ChatMessageBackgroundType.incoming(.None)
        let source = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { _ in
            UIColor.blue.setFill()
            UIBezierPath(rect: CGRect(x: 0, y: 0, width: 8, height: 8)).fill()
        }
        let bitmap = try XCTUnwrap(source.cgImage)
        for hidden in [false, true] {
            for next in [ChatMessageBackgroundType.none, .incoming(.Both)] {
                let node = ChatMessageBackground()
                let fill = try XCTUnwrap(node.view.subviews.compactMap { $0 as? UIImageView }.last)
                fill.layer.contents = bitmap
                fill.isHidden = hidden
                let before = Set((node.layer.sublayers ?? []).map(ObjectIdentifier.init))
                // .none removes the bubble; nil on a merged bubble hands its stock fill
                // to the wallpaper. Neither should snapshot the hidden backing image.
                node.animateStockFillTransition(from: type, to: next, image: nil,
                    transition: .animated(duration: 1, curve: .easeInOut))
                let added = (node.layer.sublayers ?? []).filter { !before.contains(ObjectIdentifier($0)) }
                XCTAssertEqual(added.count, hidden ? 0 : 1)
                if !hidden {
                    XCTAssertTrue((added.first?.contents as AnyObject?) === bitmap)
                }
                XCTAssertEqual(fill.isHidden, hidden)
            }
        }
    }

    func testMaterialMasksItselfAndTracksSizeOnReuse() throws {
        let view = TextBubbleGlassView(effect: nil)
        view.frame = CGRect(x: 0, y: 0, width: 90, height: 34)
        let shape = UIGraphicsImageRenderer(size: CGSize(width: 14, height: 14)).image { _ in
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: 14, height: 14)).fill()
        }.resizableImage(withCapInsets: UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6))
        view.update(shape: shape, fill: .white, text: .black, fallbackDark: false)
        XCTAssertNotNil(view.effect)
        XCTAssertFalse(view.isUserInteractionEnabled)
        XCTAssertEqual(try XCTUnwrap(view.mask).frame, view.bounds)
        view.frame.size = CGSize(width: 245, height: 82)
        view.setNeedsLayout()
        view.layoutIfNeeded()
        XCTAssertEqual(try XCTUnwrap(view.mask).frame, view.bounds)
        view.update(shape: shape, fill: .darkGray, text: .white, fallbackDark: false)
        XCTAssertNotNil(view.effect)
        XCTAssertTrue(view.accessibilityElementsHidden)
    }
}
