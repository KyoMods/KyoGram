import UIKit
import AstroSettings
import Display

final class AstroWinterWallpaper {
    let layer = CALayer()
    private let flakes = CALayer()
    private let edgeWeight = CAGradientLayer()
    private let stillFlakes = CAShapeLayer()
    private var snow: CAEmitterLayer?
    private var currentMode: AstroWinterPresentation?
    // A single, cached 26-point strip, not a screen-sized shadow or one layer per lamp.
    private let garland = CALayer()
    private var snowIsDark: Bool?
    private var currentLayout: AstroWallpaperEffectLayout?

    private static let dot: CGImage? = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4.0, height: 4.0), format: format)
        return renderer.image { renderer in
            renderer.cgContext.setFillColor(UIColor.white.cgColor)
            renderer.cgContext.fillEllipse(in: CGRect(x: 0.25, y: 0.25, width: 3.5, height: 3.5))
        }.cgImage
    }()

    init() {
        self.layer.isOpaque = false
        self.layer.masksToBounds = true
        self.layer.addSublayer(self.flakes)
        self.flakes.addSublayer(self.stillFlakes)
        // Keep the text column readable without losing snow on a full history.
        self.edgeWeight.startPoint = CGPoint(x: 0, y: 0.5)
        self.edgeWeight.endPoint = CGPoint(x: 1, y: 0.5)
        self.edgeWeight.locations = [0, 0.08, 0.24, 0.76, 0.92, 1]
        self.flakes.mask = self.edgeWeight
        self.garland.name = "KyoGram.winter.garland"
        self.layer.addSublayer(self.garland)
    }

    private func removeEmitter() {
        self.snow?.birthRate = 0
        self.snow?.emitterCells = nil
        self.snow?.removeFromSuperlayer()
        self.snow = nil
    }

    func stop() {
        self.removeEmitter()
        self.layer.removeFromSuperlayer()
    }

    func update(layout: AstroWallpaperEffectLayout, isDark: Bool, mode: AstroWinterPresentation) {
        guard self.currentLayout != layout || self.snowIsDark != isDark || self.currentMode != mode else { return }
        let previousLayout = self.currentLayout
        let paletteChanged = self.snowIsDark != isDark
        self.currentLayout = layout
        self.snowIsDark = isDark
        self.currentMode = mode
        let size = layout.size
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        self.layer.frame = CGRect(origin: .zero, size: size)
        self.flakes.frame = self.layer.bounds
        self.edgeWeight.frame = self.flakes.bounds
        self.stillFlakes.frame = self.flakes.bounds
        if paletteChanged {
            let center = AstroWallpaperEffectLayout.snowCenterOpacity(surfaceIsDark: isDark)
            self.edgeWeight.colors = [1.0, 0.85, center, center, 0.85, 1.0].map { UIColor(white: 1, alpha: $0).cgColor }
        }
        let snowColor = isDark ? UIColor.white : UIColor(rgb: 0x526d92)
        if mode == .animated {
            self.stillFlakes.path = nil
            let emitter: CAEmitterLayer
            let newEmitter = self.snow == nil
            if let current = self.snow {
                emitter = current
            } else {
                emitter = CAEmitterLayer()
                emitter.emitterShape = .line
                emitter.emitterMode = .surface
                self.flakes.addSublayer(emitter)
                self.snow = emitter
            }
            emitter.frame = self.flakes.bounds
            emitter.emitterPosition = CGPoint(x: size.width * 0.5, y: layout.emitterY)
            emitter.emitterSize = CGSize(width: size.width, height: 1)
            emitter.birthRate = AstroChatEffectsPreferences.winterParticleBirthRate(width: size.width)
            emitter.opacity = isDark ? 0.94 : 0.86
            if newEmitter || paletteChanged || previousLayout?.snowLifetime != layout.snowLifetime || previousLayout?.fallSpeed != layout.fallSpeed {
                if let dot = Self.dot {
                    let cell = CAEmitterCell()
                    cell.contents = dot
                    cell.contentsScale = 1.5
                    cell.color = snowColor.cgColor
                    cell.birthRate = 1
                    cell.lifetime = layout.snowLifetime
                    cell.lifetimeRange = 0.6
                    cell.emissionLongitude = .pi * 0.5
                    cell.emissionRange = 0.35
                    cell.velocity = layout.fallSpeed
                    cell.velocityRange = 14
                    cell.yAcceleration = 2.5
                    cell.scale = 1.05
                    cell.scaleRange = 0.25
                    cell.alphaSpeed = -0.02
                    emitter.emitterCells = [cell]
                    if newEmitter {
                        emitter.beginTime = self.flakes.convertTime(CACurrentMediaTime(), from: nil) - min(3, Double(layout.snowLifetime) * 0.35)
                    }
                }
            }
        } else {
            // Accessibility / low power: no emitter or animation. Use deterministic
            // flakes so rotating or opening the keyboard never makes the dots jitter.
            self.removeEmitter()
            let dots = CGMutablePath()
            for frame in layout.stillSnowFrames {
                dots.addEllipse(in: frame)
            }
            self.stillFlakes.path = dots
            self.stillFlakes.fillColor = snowColor.withAlphaComponent(0.82).cgColor
        }
        self.garland.frame = CGRect(x: 0, y: layout.garlandY - 2, width: size.width, height: KyoWinterString.height)
        if paletteChanged || previousLayout?.size.width != size.width || self.garland.contents == nil {
            let strand = KyoWinterString(width: size.width)
            let image = strand.image(isDark: isDark)
            self.garland.contentsScale = image.scale
            self.garland.contents = image.cgImage
        }
    }
}

/// Point-space geometry shared by the wire and the hanging glass. The strip starts
/// 6 pt below the protected top edge. Its full raster fits in the 32 pt minimum viewport.
struct KyoWinterString {
    static let height: CGFloat = 26
    struct Span {
        let start: CGPoint
        let end: CGPoint
        let sag: CGFloat

        var control: CGPoint {
            CGPoint(x: (start.x + end.x) * 0.5, y: (start.y + end.y) * 0.5 + 2 * sag)
        }

        func height(at x: CGFloat) -> CGFloat {
            let t = min(1, max(0, (x - start.x) / (end.x - start.x)))
            return (1 - t) * start.y + t * end.y + 4 * t * (1 - t) * sag
        }
    }

    struct Light {
        let anchor: CGPoint
        let tilt: CGFloat
        let drop: CGFloat
        let pearl: Bool
    }

    let width: CGFloat
    let spans: [Span]
    let lights: [Light]

    init(width: CGFloat) {
        self.width = width
        let inset = min(12, width * 0.1)
        let left = CGPoint(x: inset, y: 1.8)
        let right = CGPoint(x: width - inset, y: 1.5)
        let length = right.x - left.x
        let spans: [Span]
        if width >= 240 {
            let pin = CGPoint(x: left.x + length * 0.46, y: 3)
            spans = [
                Span(start: left, end: pin, sag: min(7.6, length * 0.019)),
                Span(start: pin, end: right, sag: min(9, length * 0.023))
            ]
        } else {
            spans = [Span(start: left, end: right, sag: min(7.5, length * 0.045))]
        }
        self.spans = spans
        let count = AstroChatEffectsPreferences.winterLightCount(width: width)
        // Slight, repeatable variations in the hang; never jitter on relayout.
        let spacing: [CGFloat] = [-0.06, 0.08, -0.02, 0.03, -0.09, 0.04, 0.08]
        let lean: [CGFloat] = [-0.12, 0.08, -0.035, 0.14, -0.08, 0.055, -0.11]
        let drops: [CGFloat] = [1.5, 2.4, 1.9, 1.4, 2.15]
        self.lights = (0 ..< count).map { index in
            let t = (CGFloat(index + 1) + spacing[index % spacing.count]) / CGFloat(count + 1)
            let x = left.x + length * t
            let span = spans.count == 2 && x > spans[0].end.x ? spans[1] : spans[0]
            return Light(anchor: CGPoint(x: x, y: span.height(at: x)), tilt: lean[index % lean.count],
                         drop: drops[index % drops.count], pearl: index % 5 == 1 || index % 5 == 3)
        }
    }

    func image(isDark: Bool) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        if #available(iOS 12.0, *) {
            format.preferredRange = .standard
        }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: self.width, height: Self.height), format: format)
        return renderer.image { output in
            let c = output.cgContext
            let cord = UIColor(rgb: isDark ? 0x697b70 : 0x46584e)
            let socket = UIColor(rgb: isDark ? 0x879184 : 0x536255)
            let rim = UIColor(rgb: isDark ? 0xc18d53 : 0x9a744d)
            let spark = UIColor(rgb: isDark ? 0xfff2d6 : 0xfff6df)
            let gold = UIColor(rgb: 0xffbd66)
            let space = CGColorSpaceCreateDeviceRGB()
            func gradient(_ colors: [UIColor], _ stops: [CGFloat]) -> CGGradient? {
                CGGradient(colorsSpace: space, colors: colors.map { $0.cgColor } as CFArray, locations: stops)
            }
            let halo = gradient([gold.withAlphaComponent(isDark ? 0.26 : 0.16), gold.withAlphaComponent(0.10),
                                 gold.withAlphaComponent(0)], [0, 0.48, 1])
            let amber = gradient([UIColor(rgb: 0xe7be82), UIColor(rgb: 0xffe6af), UIColor(rgb: 0xd79c54)], [0, 0.43, 1])
            let pearl = gradient([UIColor(rgb: 0xe4cfad), UIColor(rgb: 0xfff4da), UIColor(rgb: 0xe4be80)], [0, 0.43, 1])
            c.setLineCap(.round)
            c.setLineJoin(.round)
            let wire = CGMutablePath()
            wire.move(to: self.spans[0].start)
            for span in self.spans {
                wire.addQuadCurve(to: span.end, control: span.control)
            }
            // Wallpaper samples are global; a particular strip can match the
            // wire exactly. A fine, pale under-stroke separates that local edge.
            c.addPath(wire)
            c.setStrokeColor(UIColor(rgb: 0xf0efe3).withAlphaComponent(isDark ? 0.26 : 0.32).cgColor)
            c.setLineWidth(1.75)
            c.strokePath()
            c.addPath(wire)
            c.setStrokeColor(cord.withAlphaComponent(0.88).cgColor)
            c.setLineWidth(0.9)
            c.strokePath()
            // Small pear-shaped envelope, narrower at the neck. Each lamp hangs
            // under gravity rather than pointing perpendicular to the cord.
            let glass = CGMutablePath()
            glass.move(to: CGPoint(x: -1.05, y: 0))
            glass.addCurve(to: CGPoint(x: -1.9, y: 3.8), control1: CGPoint(x: -1.2, y: 1), control2: CGPoint(x: -2.05, y: 2.45))
            glass.addCurve(to: CGPoint(x: 0, y: 6.1), control1: CGPoint(x: -1.8, y: 5), control2: CGPoint(x: -0.78, y: 5.95))
            glass.addCurve(to: CGPoint(x: 1.9, y: 3.8), control1: CGPoint(x: 0.78, y: 5.95), control2: CGPoint(x: 1.8, y: 5))
            glass.addCurve(to: CGPoint(x: 1.05, y: 0), control1: CGPoint(x: 2.05, y: 2.45), control2: CGPoint(x: 1.2, y: 1))
            glass.closeSubpath()
            for light in self.lights {
                c.saveGState()
                c.translateBy(x: light.anchor.x, y: light.anchor.y)
                c.rotate(by: light.tilt)
                c.setLineWidth(0.85)
                c.setStrokeColor(cord.cgColor)
                c.move(to: .zero)
                c.addLine(to: CGPoint(x: 0, y: light.drop))
                c.strokePath()
                c.translateBy(x: 0, y: light.drop + 1.1)
                if let halo {
                    let center = CGPoint(x: 0, y: 3.3)
                    c.drawRadialGradient(halo, startCenter: center, startRadius: 0, endCenter: center, endRadius: 6.5, options: [])
                }
                c.setFillColor(socket.cgColor)
                c.fill(CGRect(x: -1.2, y: -1.35, width: 2.4, height: 1.6))
                c.saveGState()
                c.addPath(glass)
                c.clip()
                c.setFillColor(gold.cgColor)
                c.fill(CGRect(x: -2.2, y: 0, width: 4.4, height: 6.3))
                if let tint = light.pearl ? pearl : amber {
                    c.drawLinearGradient(tint, start: CGPoint(x: -1.7, y: 1), end: CGPoint(x: 2, y: 4),
                                         options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                }
                c.restoreGState()
                c.addPath(glass)
                c.setLineWidth(0.45)
                c.setStrokeColor(rim.withAlphaComponent(isDark ? 0.65 : 0.9).cgColor)
                c.strokePath()
                c.setStrokeColor(spark.cgColor)
                c.setLineWidth(0.6)
                c.move(to: CGPoint(x: -0.95, y: 3.45))
                c.addQuadCurve(to: CGPoint(x: -0.68, y: 1.8), control: CGPoint(x: -1.06, y: 2.65))
                c.strokePath()
                c.restoreGState()
            }
        }
    }
}
