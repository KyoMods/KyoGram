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
        func changedPixels(_ lhs: [UInt8], _ rhs: [UInt8], threshold: Int = 8) -> Int {
            guard lhs.count == rhs.count else { return -1 }
            return stride(from: 0, to: lhs.count, by: 4).reduce(0) { count, i in
                let delta = max(abs(Int(lhs[i]) - Int(rhs[i])), abs(Int(lhs[i + 1]) - Int(rhs[i + 1])), abs(Int(lhs[i + 2]) - Int(rhs[i + 2])))
                return count + (delta >= threshold ? 1 : 0)
            }
        }
        let lampBand = CGRect(x: 0, y: layout.garlandY, width: size.width, height: 24)
        let header = CGRect(x: 0, y: 0, width: size.width, height: viewport.minY)
        let lowerHalf = CGRect(x: 0, y: 500, width: size.width, height: 344)
        let emptyBand = try pixels(lampBand), emptyHeader = try pixels(header), emptyLowerHalf = try pixels(lowerHalf)
        let winter = AstroWinterWallpaper()
        host.addSublayer(winter.layer)
        winter.update(layout: layout, isDark: isDark, mode: .still)
        let ornament = try XCTUnwrap(winter.layer.sublayers?.first { $0.name == "KyoGram.winter.garland" })
        XCTAssertNotNil(ornament.contents)
        XCTAssertTrue(viewport.contains(ornament.frame))
        let flakes = try XCTUnwrap(winter.layer.sublayers?.first)
        let still = try XCTUnwrap(flakes.sublayers?.compactMap { $0 as? CAShapeLayer }.first)
        XCTAssertFalse(try XCTUnwrap(still.path).isEmpty)
        let withOrnament = try pixels(lampBand)
        ornament.isHidden = true
        let onlySnow = try pixels(lampBand)
        XCTAssertGreaterThan(changedPixels(withOrnament, onlySnow), 140)
        // Do not let snow or even a bright wire satisfy the glow/body test:
        // isolate the glass below each socket from an otherwise identical image.
        let string = KyoWinterString(width: size.width)
        for light in string.lights {
            let distance = light.drop + 1.1 + 3.2
            let x = light.anchor.x - sin(light.tilt) * distance
            let y = ornament.frame.minY + light.anchor.y + cos(light.tilt) * distance
            let body = CGRect(x: floor(x) - 2, y: floor(y) - 2, width: 5, height: 5)
            let without = try pixels(body)
            ornament.isHidden = false
            XCTAssertGreaterThan(changedPixels(try pixels(body), without), 6, "Visible glass at x=\(x), dark=\(isDark)")
            ornament.isHidden = true
        }
        ornament.isHidden = false
        XCTAssertEqual(try pixels(header), emptyHeader)
        XCTAssertEqual(try pixels(lowerHalf), emptyLowerHalf)
        // Set the wallpaper to the exact color of the wire. Hide snow and
        // sample only BETWEEN bulbs, so glass and halos cannot pass this test.
        let matching: (CGFloat, CGFloat, CGFloat) = isDark ? (105, 123, 112) : (70, 88, 78)
        screen.backgroundColor = UIColor(red: matching.0 / 255, green: matching.1 / 255,
                                        blue: matching.2 / 255, alpha: 1)
        flakes.isHidden = true
        for (lhs, rhs) in zip(string.lights, string.lights.dropFirst()) {
            let x = (lhs.anchor.x + rhs.anchor.x) * 0.5
            let arc = try XCTUnwrap(string.spans.first { x >= $0.start.x && x <= $0.end.x })
            let y = ornament.frame.minY + arc.height(at: x)
            let wire = CGRect(x: floor(x) - 3, y: floor(y) - 2, width: 7, height: 5)
            let line = try pixels(wire)
            ornament.isHidden = true
            XCTAssertGreaterThanOrEqual(changedPixels(line, try pixels(wire), threshold: 6), 2,
                                        "Bare cable disappears against its own color at x=\(x)")
            ornament.isHidden = false
        }
        screen.backgroundColor = background
        flakes.isHidden = false
        winter.stop()
        XCTAssertEqual(try pixels(lampBand), emptyBand)
    }

    func testGarlandHangsFromTheCordAndFitsTheShortestEligibleViewport() {
        for width: CGFloat in [64, 144, 239, 240, 320, 390, 430, 768, 1024, 1366] {
            let string = KyoWinterString(width: width)
            XCTAssertEqual(string.spans.count, width < 240 ? 1 : 2)
            XCTAssertEqual(string.lights.count, AstroChatEffectsPreferences.winterLightCount(width: width))
            let again = KyoWinterString(width: width)
            XCTAssertEqual(string.lights.map { $0.anchor }, again.lights.map { $0.anchor })
            if string.spans.count == 2 {
                XCTAssertEqual(string.spans[0].end, string.spans[1].start)
                XCTAssertNotEqual(string.spans[0].sag, string.spans[1].sag)
            }
            var previous: CGFloat = 0
            for light in string.lights {
                let x = light.anchor.x
                XCTAssertGreaterThan(x, previous)
                previous = x
                guard let arc = string.spans.first(where: { $0.start.x <= x && x <= $0.end.x }) else {
                    XCTFail("Unattached bulb")
                    continue
                }
                // Compare with the actual quadratic control point used to draw the cord.
                let t = (x - arc.start.x) / (arc.end.x - arc.start.x)
                let wireY = (1 - t) * (1 - t) * arc.start.y + 2 * t * (1 - t) * arc.control.y + t * t * arc.end.y
                XCTAssertEqual(light.anchor.y, wireY, accuracy: 0.0001)
                let d = light.drop + 1.1 + 3.3
                let halo = CGPoint(x: x - sin(light.tilt) * d, y: wireY + cos(light.tilt) * d)
                XCTAssertGreaterThanOrEqual(halo.x - 6.5, 0)
                XCTAssertLessThanOrEqual(halo.x + 6.5, width)
                XCTAssertGreaterThanOrEqual(halo.y - 6.5, 0)
                XCTAssertLessThanOrEqual(halo.y + 6.5, KyoWinterString.height)
            }
        }
        XCTAssertEqual(KyoWinterString.height + 6, 32)
    }

    @MainActor
    func testOrnamentRasterIsReusedAcrossScrollAndMotionButNotAcrossPalettesOrWidths() throws {
        let winter = AstroWinterWallpaper()
        let fixed = try XCTUnwrap(AstroWallpaperEffectLayout(size: CGSize(width: 390, height: 844), visibleTop: 140))
        let moved = try XCTUnwrap(AstroWallpaperEffectLayout(size: CGSize(width: 390, height: 844), visibleTop: 181))
        let split = try XCTUnwrap(AstroWallpaperEffectLayout(size: CGSize(width: 239, height: 320), visibleTop: 270))
        winter.update(layout: fixed, isDark: true, mode: .still)
        let band = try XCTUnwrap(winter.layer.sublayers?.first { $0.name == "KyoGram.winter.garland" })
        let first = try XCTUnwrap(band.contents) as AnyObject
        winter.update(layout: moved, isDark: true, mode: .animated)
        let movedImage = try XCTUnwrap(band.contents) as AnyObject
        XCTAssertTrue(first === movedImage)
        XCTAssertEqual(band.frame.minY, moved.garlandY - 2)
        winter.update(layout: moved, isDark: false, mode: .still)
        let lightImage = try XCTUnwrap(band.contents) as AnyObject
        XCTAssertFalse(first === lightImage)
        winter.update(layout: split, isDark: false, mode: .still)
        let narrowImage = try XCTUnwrap(band.contents) as AnyObject
        XCTAssertFalse(lightImage === narrowImage)
        XCTAssertEqual(band.frame.width, split.size.width)
        XCTAssertTrue(band.animationKeys()?.isEmpty ?? true)
        winter.stop()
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
