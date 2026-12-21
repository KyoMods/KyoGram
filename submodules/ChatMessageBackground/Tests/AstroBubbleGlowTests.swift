import XCTest
import UIKit
import TelegramPresentationData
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

    /// Use the real stock fill as the oracle: a barely nonzero shadow pixel is not a visible halo.
    /// The two nine-slice images have different transparent margins but the same bubble geometry.
    func testHaloRemainsVisibleJustOutsideStretchedIncomingAndOutgoingShapes() throws {
        let scale: CGFloat = 2
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let glow = ChatMessageShadowNode.Glow(color: .cyan, minCornerRadius: 5, maxCornerRadius: 16)

        for incoming in [true, false] {
            for merged in [true, false] {
                let type: ChatMessageBackgroundType = incoming
                    ? .incoming(merged ? .Both : .None) : .outgoing(merged ? .Both : .None)
                let halo = try XCTUnwrap(ChatMessageShadowNode.glowImage(type: type, glow: glow))
                let fill = messageBubbleImage(
                    maxCornerRadius: 16, minCornerRadius: 5, incoming: incoming,
                    fillColor: .white, strokeColor: .clear, neighbors: merged ? .both : .none,
                    shadow: nil, wallpaper: .color(0), knockout: false
                )
                let marginX = (halo.size.width - fill.size.width) / 2
                let marginY = (halo.size.height - fill.size.height) / 2
                // The native fill is inset by 1 pt and the halo by 10 pt. The same
                // straight center pixel must stretch in both, especially for incoming rows.
                XCTAssertEqual(marginX, 9, accuracy: 0.001)
                XCTAssertEqual(marginY, 9, accuracy: 0.001)
                XCTAssertEqual(halo.capInsets.left, fill.capInsets.left + marginX, accuracy: 0.001)
                XCTAssertEqual(halo.capInsets.top, fill.capInsets.top + marginY, accuracy: 0.001)
                for size in [CGSize(width: 92, height: 66), CGSize(width: 244, height: 117)] {
                    let bounds = CGRect(origin: .zero, size: size)
                    let renderer = UIGraphicsImageRenderer(size: size, format: format)
                    func alphaColumn(_ image: UIImage, in rect: CGRect) throws -> [UInt8] {
                        let bitmap = try XCTUnwrap(renderer.image { _ in image.draw(in: rect) }.cgImage)
                        let width = bitmap.width, height = bitmap.height
                        let rgba = try XCTUnwrap(CGContext(
                            data: nil, width: width, height: height, bitsPerComponent: 8,
                            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                                | CGBitmapInfo.byteOrder32Big.rawValue
                        ))
                        rgba.draw(bitmap, in: CGRect(x: 0, y: 0, width: width, height: height))
                        let bytes = try XCTUnwrap(rgba.data).assumingMemoryBound(to: UInt8.self)
                        return (0 ..< height).map { bytes[4 * ($0 * width + width / 2) + 3] }
                    }
                    let fillColumn = try alphaColumn(fill, in: bounds.insetBy(dx: marginX, dy: marginY))
                    let glowColumn = try alphaColumn(halo, in: bounds)
                    let edge = try XCTUnwrap(fillColumn.firstIndex { $0 >= 192 })
                    let near = edge - Int(scale), far = edge - Int(7 * scale)
                    XCTAssertGreaterThanOrEqual(far, 0)
                    guard far >= 0 else { continue }
                    XCTAssertGreaterThanOrEqual(glowColumn[near], 127, "The 1 pt outer rim must be visible")
                    XCTAssertLessThan(glowColumn[far], glowColumn[near], "The halo must fade away from the contour")
                    XCTAssertEqual(glowColumn[glowColumn.count / 2], 0, "Never tint message content")
                }
            }
        }
    }
}
