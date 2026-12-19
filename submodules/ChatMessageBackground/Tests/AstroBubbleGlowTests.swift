import XCTest
import UIKit
@testable import ChatMessageBackground

final class AstroBubbleGlowTests: XCTestCase {
    func testGlowRespectsBubbleShapeAndKeepsTheMiddleClear() throws {
        let cyan = ChatMessageShadowNode.Glow(color: .cyan, minCornerRadius: 5.0, maxCornerRadius: 16.0)
        XCTAssertNil(ChatMessageShadowNode.glowImage(type: .none, glow: cyan))
        let outgoing = try XCTUnwrap(ChatMessageShadowNode.glowImage(type: .outgoing(.None), glow: cyan))
        let cached = try XCTUnwrap(ChatMessageShadowNode.glowImage(type: .outgoing(.None), glow: cyan))
        let incoming = try XCTUnwrap(ChatMessageShadowNode.glowImage(type: .incoming(.Both), glow: cyan))
        XCTAssertTrue(outgoing === cached)
        XCTAssertFalse(outgoing === incoming)
        XCTAssertGreaterThan(outgoing.capInsets.right, 0)
        XCTAssertGreaterThan(outgoing.capInsets.bottom, 0)

        let image = try XCTUnwrap(outgoing.cgImage)
        let width = image.width
        let height = image.height
        let rgba = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        rgba.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let bytes = try XCTUnwrap(rgba.data).assumingMemoryBound(to: UInt8.self)
        XCTAssertEqual(bytes[4 * ((height / 2) * width + width / 2) + 3], 0)
        XCTAssertTrue((0 ..< width * height).contains { bytes[$0 * 4 + 3] > 0 })
    }
}
