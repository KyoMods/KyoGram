import Foundation
import UIKit
import AsyncDisplayKit
import AccountContext
import AstroSettings
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

/// A drawing-only sibling of the wallpaper, below history and all controls.
final class AstroChatWallpaperDecoration: ASDisplayNode {
    private let accountId: Int64
    private var glow: CAGradientLayer?
    private var winter: AstroWinterWallpaper?
    private var observers: [NSObjectProtocol] = []
    private let applicationState = MetaDisposable()
    private var focused = false
    private var attached = false
    private var foregroundActiveAndUnlocked = false
    private var appReduceMotion = false
    private var metrics: AstroWallpaperEffectLayout?
    private var glowLayout: AstroWallpaperEffectLayout?
    private var glowRGB: UInt32 = 0
    private var isDark = false
    private var visibleTop: CGFloat = 0

    init(context: AccountContext) {
        self.accountId = context.account.id.int64
        super.init()
        self.isLayerBacked = true
        self.clipsToBounds = true
        self.isOpaque = false
        let names: [Notification.Name] = [
            AstroChatEffectsPreferences.didChange,
            UIAccessibility.reduceMotionStatusDidChangeNotification,
            UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
            .NSProcessInfoPowerStateDidChange,
            ProcessInfo.thermalStateDidChangeNotification
        ]
        self.observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.reconcile()
            }
        }
        self.applicationState.set((combineLatest(
            context.sharedContext.applicationBindings.applicationInForeground,
            context.sharedContext.applicationBindings.applicationIsActive,
            context.sharedContext.appLockContext.isPasscodeLocked,
            context.sharedContext.presentationData |> map { $0.reduceMotion } |> distinctUntilChanged
        )
        |> deliverOnMainQueue).startStrict(next: { [weak self] foreground, active, locked, appReduceMotion in
            guard let self else { return }
            self.foregroundActiveAndUnlocked = foreground && active && !locked
            self.appReduceMotion = appReduceMotion
            self.reconcile()
        }))
    }

    deinit {
        self.applicationState.dispose()
        for observer in self.observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    override func didEnterHierarchy() {
        super.didEnterHierarchy()
        self.attached = true
        self.reconcile()
    }

    override func didExitHierarchy() {
        super.didExitHierarchy()
        self.attached = false
        self.reconcile()
    }

    func setFocused(_ value: Bool) {
        guard value != self.focused else { return }
        self.focused = value
        self.reconcile()
    }

    func update(size: CGSize, wallpaper: TelegramWallpaper, theme: PresentationTheme, contentIsDark: Bool?, visibleTop: CGFloat? = nil) {
        if let visibleTop { self.visibleTop = visibleTop }
        let metrics = AstroWallpaperEffectLayout(size: size, visibleTop: self.visibleTop)
        // No bitmap downloads, screenshots, reads of private photo data or changes to
        // the backdrop/blur sources. For photos use only the upstream display metadata.
        let isDark: Bool
        let surfaceRGB: UInt32?
        switch wallpaper {
        case let .color(rgb):
            surfaceRGB = rgb
            isDark = AstroWallpaperEffectLayout.luminance(rgb) < 0.34
        case let .gradient(value) where !value.colors.isEmpty:
            surfaceRGB = value.colors.first
            isDark = value.colors.map(AstroWallpaperEffectLayout.luminance).reduce(0, +) / Double(value.colors.count) < 0.34
        default:
            surfaceRGB = nil
            isDark = contentIsDark ?? theme.overallDarkAppearance
        }
        let rgb = AstroWallpaperEffectLayout.glowRGB(accent: theme.list.itemAccentColor.rgb, surfaceIsDark: isDark, surfaceRGB: surfaceRGB)
        guard self.metrics != metrics || self.glowRGB != rgb || self.isDark != isDark else { return }
        self.metrics = metrics
        self.glowRGB = rgb
        self.isDark = isDark
        self.reconcile()
    }

    private func reconcile() {
        let reduced = self.appReduceMotion || UIAccessibility.isReduceMotionEnabled || UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled
        let thermal = ProcessInfo.processInfo.thermalState
        let power = ProcessInfo.processInfo.isLowPowerModeEnabled || thermal == .serious || thermal == .critical
        let active = self.attached && self.focused && self.foregroundActiveAndUnlocked
        func plays(_ effect: AstroChatEffect) -> Bool {
            AstroChatEffectsPreferences.shared.playsWallpaperDecoration(effect, accountId: self.accountId, compatibleWallpaper: true, visibleAndActive: active, accessibilityPrefersStill: reduced, powerPrefersStill: power)
        }

        if let metrics, plays(.wallpaperGlow) {
            self.updateGlow(metrics)
        } else if let glow {
            glow.removeAllAnimations()
            glow.removeFromSuperlayer()
            self.glow = nil
            self.glowLayout = nil
        }

        if let metrics, plays(.winterWallpaper) {
            let winter: AstroWinterWallpaper
            if let current = self.winter {
                winter = current
            } else {
                winter = AstroWinterWallpaper()
                self.layer.addSublayer(winter.layer)
                self.winter = winter
            }
            winter.update(layout: metrics, isDark: self.isDark)
        } else if let winter {
            winter.stop()
            self.winter = nil
        }
    }

    private func updateGlow(_ layout: AstroWallpaperEffectLayout) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let glow: CAGradientLayer
        if let current = self.glow {
            glow = current
        } else {
            glow = CAGradientLayer()
            glow.type = .radial
            glow.startPoint = CGPoint(x: 0.5, y: 0.5)
            glow.endPoint = CGPoint(x: 1, y: 1)
            glow.locations = [0, 0.46, 1]
            self.layer.insertSublayer(glow, at: 0)
            self.glow = glow
        }
        let ink = UIColor(rgb: self.glowRGB)
        glow.colors = [ink.withAlphaComponent(self.isDark ? 0.39 : 0.30).cgColor, ink.withAlphaComponent(self.isDark ? 0.18 : 0.14).cgColor, ink.withAlphaComponent(0).cgColor]
        if self.glowLayout != layout {
            self.glowLayout = layout
            glow.bounds = CGRect(origin: .zero, size: layout.glowSize)
            glow.position = layout.glowStart
            let drift = CABasicAnimation(keyPath: "position")
            drift.fromValue = NSValue(cgPoint: layout.glowStart)
            drift.toValue = NSValue(cgPoint: layout.glowEnd)
            drift.duration = 6.5
            drift.autoreverses = true
            drift.repeatCount = .infinity
            drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            glow.add(drift, forKey: "KyoGram.wallpaperGlow")
        }
    }
}

private final class AstroWinterWallpaper {
    let layer = CALayer()
    private let snow = CAEmitterLayer()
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
        self.layer.addSublayer(self.snow)
        self.layer.addSublayer(self.cable)
        for lamp in self.lamps {
            self.layer.addSublayer(lamp)
        }
        self.snow.emitterShape = .line
        self.snow.emitterMode = .surface
        self.cable.fillColor = UIColor.clear.cgColor
        self.cable.lineWidth = 1.15
    }

    func stop() {
        self.snow.birthRate = 0.0
        self.snow.emitterCells = nil
        self.layer.removeFromSuperlayer()
    }

    func update(layout: AstroWallpaperEffectLayout, isDark: Bool) {
        guard self.currentLayout != layout || self.snowIsDark != isDark else { return }
        let previousLayout = self.currentLayout
        self.currentLayout = layout
        let size = layout.size
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.layer.frame = CGRect(origin: .zero, size: size)
        self.snow.frame = self.layer.bounds
        self.snow.emitterPosition = CGPoint(x: size.width * 0.5, y: layout.emitterY)
        self.snow.emitterSize = CGSize(width: size.width, height: 1.0)
        self.snow.birthRate = AstroChatEffectsPreferences.winterParticleBirthRate(width: size.width)
        self.cable.frame = self.layer.bounds
        for lamp in self.lamps {
            lamp.frame = self.layer.bounds
        }
        if previousLayout?.snowLifetime != layout.snowLifetime || previousLayout?.fallSpeed != layout.fallSpeed || self.snowIsDark != isDark {
            guard let dot = Self.dot else { CATransaction.commit(); return }
            self.snowIsDark = isDark
            let cell = CAEmitterCell()
            cell.contents = dot
            cell.contentsScale = 1.5
            cell.color = (isDark ? UIColor.white : UIColor(rgb: 0x587590)).cgColor
            cell.birthRate = 1.0
            cell.lifetime = layout.snowLifetime
            cell.lifetimeRange = 0.6
            cell.emissionLongitude = .pi * 0.5
            cell.emissionRange = 0.35
            cell.velocity = layout.fallSpeed
            cell.velocityRange = 14.0
            cell.yAcceleration = 2.5
            cell.scale = 0.81
            cell.scaleRange = 0.25
            cell.alphaRange = 0.12
            cell.alphaSpeed = -0.025
            self.snow.emitterCells = [cell]
            if previousLayout == nil {
                // Use layer-local time. A few already falling flakes on entry,
                // without a burst, extra particles, or a display link.
                self.snow.beginTime = self.layer.convertTime(CACurrentMediaTime(), from: nil) - min(3.0, Double(layout.snowLifetime) * 0.35)
            }
        }
        self.snow.opacity = isDark ? 0.86 : 0.78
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
            paths[index % paths.count].addEllipse(in: CGRect(x: x - 2.25, y: y, width: 4.5, height: 6.0))
        }
        for (index, lamp) in self.lamps.enumerated() {
            lamp.path = paths[index]
            lamp.fillColor = UIColor(rgb: colors[index]).withAlphaComponent(0.91).cgColor
        }
        CATransaction.commit()
    }
}
