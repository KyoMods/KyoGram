import XCTest
import UIKit
import AsyncDisplayKit
import Display
import TelegramPresentationData
@testable import ChatMessageBackground

final class AstroBubbleGlowTests: XCTestCase {
    /// Quartz borrows this buffer only while drawing. The samples read below
    /// belong to Swift and cannot outlive a CGContext-owned data pointer.
    private func alphaPixels(_ image: CGImage) throws -> [UInt8] {
        let width = image.width, height = image.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        try rgba.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) in
            let context = try XCTUnwrap(CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            context.flush()
        }
        return stride(from: 3, to: rgba.count, by: 4).map { rgba[$0] }
    }

    private func alphaColumn(_ image: CGImage) throws -> [UInt8] {
        let pixels = try self.alphaPixels(image)
        return (0 ..< image.height).map { pixels[$0 * image.width + image.width / 2] }
    }

    func testAlphaReaderPreservesAnOpaqueCenterAndClearEdges() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8), format: format).image { renderer in
            renderer.cgContext.setFillColor(UIColor.white.cgColor)
            renderer.cgContext.fill(CGRect(x: 2, y: 2, width: 4, height: 4))
        }
        let column = try self.alphaColumn(XCTUnwrap(image.cgImage))
        XCTAssertEqual(column, [UInt8](repeating: 0, count: 4) + [UInt8](repeating: 255, count: 8) + [UInt8](repeating: 0, count: 4))
    }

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
        let pixels = try self.alphaPixels(image)
        XCTAssertEqual(pixels[(height / 2) * width + width / 2], 0)
        XCTAssertTrue(pixels.contains { $0 > 0 })
    }

    func testReducedTransparencyDrawsOnlyAnOpaqueOutline() throws {
        let soft = ChatMessageShadowNode.Glow(color: .white, minCornerRadius: 5, maxCornerRadius: 16)
        let solid = ChatMessageShadowNode.Glow(color: .white, minCornerRadius: 5, maxCornerRadius: 16, solidOutline: true)
        let smooth = try XCTUnwrap(ChatMessageShadowNode.glowImage(type: .incoming(.Both), glow: soft))
        let crisp = try XCTUnwrap(ChatMessageShadowNode.glowImage(type: .incoming(.Both), glow: solid))
        XCTAssertFalse(smooth === crisp)
        let a = try self.alphaColumn(XCTUnwrap(smooth.cgImage))
        let b = try self.alphaColumn(XCTUnwrap(crisp.cgImage))
        XCTAssertEqual(a.count, b.count)
        XCTAssertGreaterThanOrEqual(b.max() ?? 0, 248)
        XCTAssertEqual(b[b.count / 2], 0)
        XCTAssertTrue(zip(a, b).contains { $0.0 > 4 && $0.1 == 0 }, "Accessible outline must not retain the soft shadow")
    }

    @MainActor
    private func render(_ layer: CALayer, bounds: CGRect, renderer: UIGraphicsImageRenderer) throws -> CGImage {
        let host = CALayer()
        host.frame = bounds
        host.addSublayer(layer)
        host.layoutIfNeeded()
        layer.displayIfNeeded()
        return try XCTUnwrap(renderer.image { imageContext in host.render(in: imageContext.cgContext) }.cgImage)
    }

    /// Use the real stock fill as the oracle: a barely nonzero shadow pixel is not a visible halo.
    /// The two nine-slice images have different transparent margins but the same bubble geometry.
    @MainActor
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
                    // UIImage.draw(in:) is not the stretch path used in the client.
                    let fillView = UIImageView(image: fill)
                    fillView.frame = bounds.insetBy(dx: marginX, dy: marginY)
                    let fillBitmap = try self.render(fillView.layer, bounds: bounds, renderer: renderer)
                    let haloNode = ASImageNode()
                    haloNode.isLayerBacked = true
                    haloNode.displaysAsynchronously = false
                    haloNode.displayWithoutProcessing = true
                    haloNode.frame = bounds
                    haloNode.image = halo
                    let glowBitmap = try self.render(haloNode.layer, bounds: bounds, renderer: renderer)
                    XCTAssertNotNil(haloNode.layer.contents)
                    XCTAssertLessThan(haloNode.layer.contentsCenter.width, 1)
                    let fillColumn = try self.alphaColumn(fillBitmap)
                    let glowColumn = try self.alphaColumn(glowBitmap)
                    // If the reference itself is blank, identify the stage and shape.
                    // Do not substitute a guessed edge or relax the visibility requirement.
                    let sourceFill = try self.alphaColumn(XCTUnwrap(fill.cgImage))
                    let edge = try XCTUnwrap(fillColumn.firstIndex { $0 >= 192 },
                        "Stock fill edge missing: incoming=\(incoming) merged=\(merged) size=\(size); center-column max alpha source=\(sourceFill.max() ?? 0), stretched=\(fillColumn.max() ?? 0)")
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
