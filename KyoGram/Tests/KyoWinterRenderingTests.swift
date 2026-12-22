import UIKit
import XCTest
import AstroSettings

final class KyoWinterRenderingTests: XCTestCase {
    @MainActor
    func testGarlandAndStaticSnowRenderInsideClippedKeyboardViewport() throws {
        try assertGarlandRendering(isDark: true, background: .black)
        try assertGarlandRendering(isDark: false, background: .white)
    }

    @MainActor
    private func assertGarlandRendering(isDark: Bool, background: UIColor) throws {
        let size = CGSize(width: 390, height: 844)
        // Replicate a private chat with Telegram's top wallpaper fade
        // and a pinned panel; neither may overlap the ornament host.
        let viewport = try XCTUnwrap(AstroWallpaperEffectLayout.ornamentViewport(size: size, visibleTop: 139, visibleBottom: 499, topWallpaperOverlayBottom: 181))
        let layout = try XCTUnwrap(AstroWallpaperEffectLayout(size: size, visibleTop: viewport.minY))
        XCTAssertEqual(viewport.minY, 181)
        let screen = UIView(frame: CGRect(origin: .zero, size: size))
        screen.backgroundColor = background
        let host = CALayer()
        host.masksToBounds = true
        host.bounds = viewport
        host.position = CGPoint(x: viewport.midX, y: viewport.midY)
        screen.layer.addSublayer(host)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        func pixels(_ rect: CGRect) throws -> [UInt8] {
            let frame = renderer.image { screen.layer.render(in: $0.cgContext) }
            let image = try XCTUnwrap(frame.cgImage?.cropping(to: rect))
            var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
            try bytes.withUnsafeMutableBytes { storage in
                let context = try XCTUnwrap(CGContext(data: storage.baseAddress, width: image.width, height: image.height,
                    bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(image, in: CGRect(x: 0, y: 0, width: CGFloat(image.width), height: CGFloat(image.height)))
            }
            return bytes
        }
        func changedPixels(_ lhs: [UInt8], _ rhs: [UInt8]) -> Int {
            guard lhs.count == rhs.count else { return -1 }
            return stride(from: 0, to: lhs.count, by: 4).reduce(0) { count, i in
                let delta = max(abs(Int(lhs[i]) - Int(rhs[i])), abs(Int(lhs[i + 1]) - Int(rhs[i + 1])), abs(Int(lhs[i + 2]) - Int(rhs[i + 2])))
                return count + (delta >= 8 ? 1 : 0)
            }
        }
        let lampBand = CGRect(x: 0, y: layout.garlandY, width: size.width, height: 24)
        let header = CGRect(x: 0, y: 0, width: size.width, height: viewport.minY)
        let lowerHalf = CGRect(x: 0, y: 500, width: size.width, height: 344)
        let emptyBand = try pixels(lampBand), emptyHeader = try pixels(header), emptyLowerHalf = try pixels(lowerHalf)
        let winter = AstroWinterWallpaper()
        host.addSublayer(winter.layer)
        winter.update(layout: layout, isDark: isDark, mode: .still)
        let shapes = (winter.layer.sublayers ?? []).compactMap { $0 as? CAShapeLayer }
        XCTAssertEqual(shapes.count, 5, "Contrasting cable and outline, three lamp colors")
        for shape in shapes {
            let path = try XCTUnwrap(shape.path)
            XCTAssertFalse(path.isEmpty)
            XCTAssertTrue(viewport.contains(path.boundingBoxOfPath))
        }
        let flakes = try XCTUnwrap(winter.layer.sublayers?.first)
        let still = try XCTUnwrap(flakes.sublayers?.compactMap { $0 as? CAShapeLayer }.first)
        XCTAssertFalse(try XCTUnwrap(still.path).isEmpty)
        for lamp in shapes.suffix(3) {
            let path = try XCTUnwrap(lamp.path)
            XCTAssertGreaterThanOrEqual(path.boundingBoxOfPath.height, 10.9)
        }
        XCTAssertGreaterThan(changedPixels(try pixels(lampBand), emptyBand), 300, "The larger garland must produce visible pixels across the chat")
        XCTAssertEqual(try pixels(header), emptyHeader)
        XCTAssertEqual(try pixels(lowerHalf), emptyLowerHalf)
        winter.stop()
        XCTAssertEqual(try pixels(lampBand), emptyBand)
    }

    @MainActor
    func testAnimatedSnowHasRenderableCellsAndStopsInStillMode() throws {
        let layout = try XCTUnwrap(AstroWallpaperEffectLayout(size: CGSize(width: 390, height: 844), visibleTop: 91))
        let host = CALayer()
        let winter = AstroWinterWallpaper()
        host.addSublayer(winter.layer)
        winter.update(layout: layout, isDark: false, mode: .animated)
        let flakes = try XCTUnwrap(winter.layer.sublayers?.first)
        let emitter = try XCTUnwrap(flakes.sublayers?.compactMap { $0 as? CAEmitterLayer }.first)
        XCTAssertGreaterThan(emitter.birthRate, 0)
        XCTAssertNotNil(try XCTUnwrap(emitter.emitterCells?.first).contents)
        winter.update(layout: layout, isDark: false, mode: .still)
        XCTAssertNil(emitter.superlayer)
        winter.stop()
        XCTAssertNil(winter.layer.superlayer)
    }
}
