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
    private let cable = CAShapeLayer()
    private let lamps = [CAShapeLayer(), CAShapeLayer(), CAShapeLayer()]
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
        self.layer.addSublayer(self.cable)
        for lamp in self.lamps {
            self.layer.addSublayer(lamp)
        }
        self.cable.fillColor = UIColor.clear.cgColor
        self.cable.lineWidth = 1.15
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
        self.cable.frame = self.layer.bounds
        for lamp in self.lamps {
            lamp.frame = self.layer.bounds
        }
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
        let margin: CGFloat = 13.0
        let width = max(0.0, size.width - 2.0 * margin)
        let start = layout.garlandY
        let drape: CGFloat = min(18.0, width * 0.055)
        let cord = CGMutablePath()
        cord.move(to: CGPoint(x: margin, y: start))
        cord.addQuadCurve(to: CGPoint(x: margin + width, y: start), control: CGPoint(x: margin + width * 0.5, y: start + drape))
        self.cable.path = cord
        self.cable.strokeColor = (isDark ? UIColor.white : UIColor(rgb: 0x46534c)).withAlphaComponent(0.52).cgColor

        let count = AstroChatEffectsPreferences.winterLightCount(width: size.width)
        let colors: [UInt32] = isDark ? [0xffc376, 0x8cddc4, 0xff9f9e] : [0xa66c22, 0x2d846d, 0xb15b55]
        let paths = self.lamps.map { _ in CGMutablePath() }
        for index in 0 ..< count {
            let position = CGFloat(index + 1) / CGFloat(count + 1)
            let x = margin + width * position
            let y = start + 2.0 * drape * position * (1.0 - position)
            paths[index % paths.count].addEllipse(in: CGRect(x: x - 2.7, y: y, width: 5.4, height: 7.0))
        }
        for (index, lamp) in self.lamps.enumerated() {
            lamp.path = paths[index]
            lamp.fillColor = UIColor(rgb: colors[index]).cgColor
            lamp.lineWidth = 0.8
            lamp.strokeColor = (isDark ? UIColor.black : UIColor.white).withAlphaComponent(0.75).cgColor
        }
    }
}
