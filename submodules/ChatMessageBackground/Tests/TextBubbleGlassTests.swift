import XCTest
import UIKit
@testable import ChatMessageBackground

final class TextBubbleGlassTests: XCTestCase {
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
