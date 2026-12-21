import Foundation
import UIKit
import AsyncDisplayKit
import AccountContext
import AstroSettings
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import WallpaperBackgroundNode

/// The glow belongs behind history. Its companion ornaments sit above the rows,
/// below every control (never inside Telegram's sampled bubble wallpaper).
final class AstroChatWallpaperDecoration: ASDisplayNode {
    let ornamentNode = ASDisplayNode()
    private let accountId: Int64
    private var glow: CAGradientLayer?
    private var winter: AstroWinterWallpaper?
    private var observers: [NSObjectProtocol] = []
    private let applicationState = MetaDisposable()
    private let wallpaperStats = MetaDisposable()
    private var focused = false
    private var attached = false
    private var historyDisplayed = true
    private var foregroundActiveAndUnlocked = false
    private var appReduceMotion = false
    private var metrics: AstroWallpaperEffectLayout?
    private var glowLayout: AstroWallpaperEffectLayout?
    private var glowMode: AstroWallpaperEffectPresentation?
    private var glowClock = AstroWallpaperGlowClock()
    private var paletteInput: AstroWallpaperEffectPalette.Input?
    private var palette: AstroWallpaperEffectPalette?
    private var contentIsDark: Bool?
    private var visibleTop: CGFloat = 0
    private var ornamentSpaceAvailable = false

    init(context: AccountContext, backgroundNode: WallpaperBackgroundNode) {
        self.accountId = context.account.id.int64
        super.init()
        self.isLayerBacked = true
        self.clipsToBounds = true
        self.isOpaque = false
        self.ornamentNode.isLayerBacked = true
        self.ornamentNode.isOpaque = false
        self.ornamentNode.clipsToBounds = true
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
        self.wallpaperStats.set((backgroundNode.contentStatsSignal
        |> map { $0?.isDark }
        |> distinctUntilChanged
        |> deliverOnMainQueue).startStrict(next: { [weak self] contentIsDark in
            guard let self else { return }
            self.contentIsDark = contentIsDark
            let palette = self.paletteInput?.resolve(contentIsDark: contentIsDark)
            guard self.palette != palette else { return }
            self.palette = palette
            self.reconcile()
        }))
    }

    deinit {
        self.applicationState.dispose()
        self.wallpaperStats.dispose()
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

    func setHistoryDisplayed(_ value: Bool) {
        guard value != self.historyDisplayed else { return }
        self.historyDisplayed = value
        self.reconcile()
    }

    func update(size: CGSize, wallpaper: TelegramWallpaper, theme: PresentationTheme, visibleTop: CGFloat? = nil, ornamentSpaceAvailable: Bool? = nil) {
        if let visibleTop { self.visibleTop = visibleTop }
        let metrics = AstroWallpaperEffectLayout(size: size, visibleTop: self.visibleTop)
        // The wallpaper node owns the asynchronous image and publishes its metadata
        // independently. Decorations never read or sample pixels themselves.
        let colors: [UInt32]
        switch wallpaper {
        case let .color(rgb):
            colors = [rgb]
        case let .gradient(value):
            colors = value.colors
        case let .file(value) where value.isPattern:
            colors = AstroWallpaperEffectPalette.displayedPatternStops(value.settings.colors, intensity: value.settings.intensity)
        default:
            colors = []
        }
        let input = AstroWallpaperEffectPalette.Input(
            accent: theme.list.itemAccentColor.rgb,
            themeIsDark: theme.overallDarkAppearance,
            surfaceColors: colors
        )
        let ornamentsFit = ornamentSpaceAvailable ?? self.ornamentSpaceAvailable
        guard self.metrics != metrics || self.paletteInput != input || self.ornamentSpaceAvailable != ornamentsFit else { return }
        self.metrics = metrics
        self.ornamentSpaceAvailable = ornamentsFit
        self.paletteInput = input
        self.palette = input.resolve(contentIsDark: self.contentIsDark)
        self.reconcile()
    }

    private func reconcile() {
        let reduceMotion = self.appReduceMotion || UIAccessibility.isReduceMotionEnabled
        let suppressTint = UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled
        let reduced = reduceMotion || suppressTint
        let thermal = ProcessInfo.processInfo.thermalState
        let power = ProcessInfo.processInfo.isLowPowerModeEnabled || thermal == .serious || thermal == .critical
        let active = self.attached && self.focused && self.historyDisplayed && self.foregroundActiveAndUnlocked
        let glowMode = AstroWallpaperEffectLayout.glowPresentation(
            enabled: AstroChatEffectsPreferences.shared.isEnabled(.wallpaperGlow, accountId: self.accountId),
            visibleAndActive: active,
            preferStill: reduceMotion || power,
            suppressTint: suppressTint,
            critical: thermal == .critical
        )
        if let metrics, let palette, glowMode != .hidden {
            self.updateGlow(metrics, palette: palette, mode: glowMode)
        } else if let glow {
            glow.removeAllAnimations()
            glow.removeFromSuperlayer()
            self.glow = nil
            self.glowLayout = nil
            self.glowMode = nil
            self.glowClock = AstroWallpaperGlowClock()
        }

        let mode = AstroWallpaperEffectLayout.winterPresentation(
            enabled: AstroChatEffectsPreferences.shared.isEnabled(.winterWallpaper, accountId: self.accountId),
            visibleAndActive: active && self.ornamentSpaceAvailable,
            preferStill: reduced || power,
            critical: thermal == .critical
        )
        if let metrics, let palette, mode != .hidden {
            let winter: AstroWinterWallpaper
            if let current = self.winter {
                winter = current
            } else {
                winter = AstroWinterWallpaper()
                self.ornamentNode.layer.addSublayer(winter.layer)
                self.winter = winter
            }
            winter.update(layout: metrics, isDark: palette.isDark, mode: mode)
        } else if let winter {
            winter.stop()
            self.winter = nil
        }
    }

    private func updateGlow(_ layout: AstroWallpaperEffectLayout, palette: AstroWallpaperEffectPalette, mode: AstroWallpaperEffectPresentation) {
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
        let ink = UIColor(rgb: palette.glowRGB)
        glow.colors = [ink.withAlphaComponent(palette.isDark ? 0.39 : 0.30).cgColor, ink.withAlphaComponent(palette.isDark ? 0.18 : 0.14).cgColor, ink.withAlphaComponent(0).cgColor]
        let animationKey = "KyoGram.wallpaperGlow"
        if self.glowLayout != layout || self.glowMode != mode || (mode == .animated && glow.animation(forKey: animationKey) == nil) {
            let sameLayout = self.glowLayout == layout
            let frozenPosition = sameLayout && self.glowMode == .animated ? glow.presentation()?.position : nil
            if !sameLayout {
                self.glowClock = AstroWallpaperGlowClock()
            }
            self.glowLayout = layout
            self.glowMode = mode
            glow.bounds = CGRect(origin: .zero, size: layout.glowSize)
            glow.position = layout.glowStart
            let now = glow.convertTime(CACurrentMediaTime(), from: nil)
            if mode == .still {
                if let frozenPosition {
                    self.glowClock.pause(at: now)
                    glow.position = frozenPosition
                } else {
                    self.glowClock = AstroWallpaperGlowClock()
                }
                glow.removeAnimation(forKey: animationKey)
                return
            }
            let drift = CABasicAnimation(keyPath: "position")
            drift.fromValue = NSValue(cgPoint: layout.glowStart)
            drift.toValue = NSValue(cgPoint: layout.glowEnd)
            drift.duration = AstroWallpaperGlowClock.driftDuration
            drift.beginTime = self.glowClock.animationBeginTime(at: now)
            drift.autoreverses = true
            drift.repeatCount = .infinity
            drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            glow.add(drift, forKey: animationKey)
        }
    }
}

private final class AstroWinterWallpaper {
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
            let height = max(0, size.height - layout.emitterY - 10)
            for i in 0 ..< 20 {
                let x = size.width * CGFloat((i * 43 + 3) % 101) / 100
                let y = layout.emitterY + 6 + height * CGFloat((i * 59 + 13) % 101) / 100
                let diameter: CGFloat = i.isMultiple(of: 3) ? 3.8 : 2.8
                dots.addEllipse(in: CGRect(x: x, y: y, width: diameter, height: diameter))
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
