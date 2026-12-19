import Foundation
import UIKit
import AccountContext
import AstroSettings
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

/// Compositor-only decoration: never redraws bubble masks, samples photos,
/// or remains alive behind a locked, backgrounded or inactive chat.
final class AstroChatWallpaperDecoration {
    private let accountId: Int64
    private weak var wallpaperLayer: CALayer?
    private var glow: CAGradientLayer?
    private var winter: AstroWinterWallpaper?
    private var observers: [NSObjectProtocol] = []
    private let applicationState = MetaDisposable()
    private var focused = false
    private var foregroundActiveAndUnlocked = false
    private var appReduceMotion = false
    private var compatibleWallpaper = false
    private var size = CGSize.zero
    private var currentTint: UIColor?
    private var isDark = false
    private var visibleTop: CGFloat = 0.0

    init(context: AccountContext, wallpaperLayer: CALayer, refreshMessageMaterial: @escaping () -> Void) {
        self.accountId = context.account.id.int64
        self.wallpaperLayer = wallpaperLayer
        let names: [Notification.Name] = [
            AstroChatEffectsPreferences.didChange,
            AstroPowerPreferences.didChange,
            UIAccessibility.reduceMotionStatusDidChangeNotification,
            UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
            .NSProcessInfoPowerStateDidChange,
            ProcessInfo.thermalStateDidChangeNotification
        ]
        self.observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self else { return }
                self.reconcile()
                if name == AstroChatEffectsPreferences.didChange || name == UIAccessibility.reduceTransparencyStatusDidChangeNotification || name == UIAccessibility.darkerSystemColorsStatusDidChangeNotification {
                    refreshMessageMaterial()
                }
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
        self.removeGlow()
        self.removeWinter()
    }

    func setFocused(_ value: Bool) {
        guard value != self.focused else { return }
        self.focused = value
        self.reconcile()
    }

    func update(size: CGSize, wallpaper: TelegramWallpaper, theme: PresentationTheme, visibleTop: CGFloat? = nil) {
        let compatible: Bool
        switch wallpaper {
        case .color, .gradient: compatible = true
        default: compatible = false
        }
        let tint = theme.list.itemAccentColor.withAlphaComponent(theme.overallDarkAppearance ? 0.13 : 0.08)
        let visibleTop = visibleTop.flatMap { $0.isFinite ? $0 : nil } ?? self.visibleTop
        if self.size != size || self.compatibleWallpaper != compatible || self.currentTint != tint || self.visibleTop != visibleTop || self.isDark != theme.overallDarkAppearance {
            self.size = size
            self.compatibleWallpaper = compatible
            self.currentTint = tint
            self.isDark = theme.overallDarkAppearance
            self.visibleTop = visibleTop
            self.reconcile()
        }
    }

    private func removeGlow() {
        self.glow?.removeAllAnimations()
        self.glow?.removeFromSuperlayer()
        self.glow = nil
    }

    private func removeWinter() {
        self.winter?.stop()
        self.winter = nil
    }

    private func reconcile() {
        let accessibilityPrefersStill = self.appReduceMotion || UIAccessibility.isReduceMotionEnabled || UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled
        let thermal = ProcessInfo.processInfo.thermalState
        let powerPrefersStill = ProcessInfo.processInfo.isLowPowerModeEnabled || thermal == .serious || thermal == .critical || AstroPowerPreferences()[.cap60]
        guard let wallpaperLayer = self.wallpaperLayer, let tint = self.currentTint,
              self.size.width.isFinite, self.size.height.isFinite,
              self.size.width > 0.0, self.size.height > 0.0 else {
            self.removeGlow()
            self.removeWinter()
            return
        }

        func plays(_ effect: AstroChatEffect) -> Bool {
            return AstroChatEffectsPreferences.shared.playsWallpaperDecoration(effect, accountId: self.accountId, compatibleWallpaper: self.compatibleWallpaper, visibleAndActive: self.focused && self.foregroundActiveAndUnlocked, accessibilityPrefersStill: accessibilityPrefersStill, powerPrefersStill: powerPrefersStill)
        }

        if plays(.wallpaperGlow) {
            self.updateGlow(in: wallpaperLayer, tint: tint)
        } else {
            self.removeGlow()
        }
        if plays(.winterWallpaper) && self.size.width >= 64.0 && self.size.height >= 120.0 {
            let winter = self.winter ?? AstroWinterWallpaper()
            if self.winter == nil {
                wallpaperLayer.addSublayer(winter.layer)
                self.winter = winter
            }
            winter.update(size: self.size, visibleTop: self.visibleTop, isDark: self.isDark)
        } else {
            self.removeWinter()
        }
    }

    private func updateGlow(in wallpaperLayer: CALayer, tint: UIColor) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let glow: CAGradientLayer
        if let current = self.glow {
            glow = current
        } else {
            glow = CAGradientLayer()
            glow.zPosition = 100.0
            glow.startPoint = CGPoint(x: 0.15, y: 0.05)
            glow.endPoint = CGPoint(x: 0.85, y: 0.9)
            glow.opacity = 0.48
            wallpaperLayer.addSublayer(glow)
            self.glow = glow
        }
        glow.frame = CGRect(origin: .zero, size: self.size)
        glow.colors = [tint.cgColor, tint.withAlphaComponent(0.0).cgColor]
        if glow.animation(forKey: "AstroGram.wallpaperGlow") == nil {
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 0.48
            pulse.toValue = 1.0
            pulse.duration = 7.0
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            glow.add(pulse, forKey: "AstroGram.wallpaperGlow")
        }
        CATransaction.commit()
    }
}


private final class AstroWinterWallpaper {
    let layer = CALayer()
    private let snow = CAEmitterLayer()
    private let cable = CAShapeLayer()
    private let lamps = [CAShapeLayer(), CAShapeLayer(), CAShapeLayer()]
    private var snowIsDark: Bool?

    private static let dot: CGImage? = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4.0, height: 4.0), format: format)
        return renderer.image { renderer in
            renderer.cgContext.setFillColor(UIColor.white.cgColor)
            renderer.cgContext.fillEllipse(in: CGRect(x: 0.5, y: 0.5, width: 3.0, height: 3.0))
        }.cgImage
    }()

    init() {
        self.layer.zPosition = 101.0
        self.layer.masksToBounds = true
        self.layer.addSublayer(self.snow)
        self.layer.addSublayer(self.cable)
        for lamp in self.lamps {
            self.layer.addSublayer(lamp)
        }
        self.snow.emitterShape = .line
        self.snow.emitterMode = .surface
        self.cable.fillColor = UIColor.clear.cgColor
        self.cable.lineWidth = 0.7
    }

    func stop() {
        self.snow.birthRate = 0.0
        self.snow.emitterCells = nil
        self.layer.removeFromSuperlayer()
    }

    func update(size: CGSize, visibleTop: CGFloat, isDark: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.layer.frame = CGRect(origin: .zero, size: size)
        self.snow.frame = self.layer.bounds
        self.snow.emitterPosition = CGPoint(x: size.width * 0.5, y: -7.0)
        self.snow.emitterSize = CGSize(width: size.width, height: 1.0)
        self.snow.birthRate = AstroChatEffectsPreferences.winterParticleBirthRate(width: size.width)
        self.cable.frame = self.layer.bounds
        for lamp in self.lamps {
            lamp.frame = self.layer.bounds
        }
        if self.snowIsDark != isDark, let dot = Self.dot {
            self.snowIsDark = isDark
            let cell = CAEmitterCell()
            cell.contents = dot
            cell.color = (isDark ? UIColor.white : UIColor(rgb: 0x68829b)).cgColor
            cell.birthRate = 1.0
            cell.lifetime = 5.2
            cell.lifetimeRange = 0.6
            cell.emissionLongitude = .pi * 0.5
            cell.emissionRange = 0.35
            cell.velocity = 43.0
            cell.velocityRange = 14.0
            cell.yAcceleration = 5.0
            cell.scale = 0.6
            cell.scaleRange = 0.25
            cell.alphaRange = 0.12
            cell.alphaSpeed = -0.07
            self.snow.emitterCells = [cell]
        }
        self.snow.opacity = isDark ? 0.54 : 0.58
        let margin: CGFloat = 13.0
        let width = max(0.0, size.width - 2.0 * margin)
        let start = min(size.height * 0.28, max(20.0, visibleTop + 7.0))
        let drape: CGFloat = min(9.0, width * 0.035)
        let cord = CGMutablePath()
        cord.move(to: CGPoint(x: margin, y: start))
        cord.addQuadCurve(to: CGPoint(x: margin + width, y: start), control: CGPoint(x: margin + width * 0.5, y: start + drape))
        self.cable.path = cord
        self.cable.strokeColor = (isDark ? UIColor.white : UIColor(rgb: 0x46534c)).withAlphaComponent(0.23).cgColor

        let count = AstroChatEffectsPreferences.winterLightCount(width: size.width)
        let colors: [UInt32] = isDark ? [0xffc376, 0x8cddc4, 0xff9f9e] : [0xa66c22, 0x2d846d, 0xb15b55]
        let paths = self.lamps.map { _ in CGMutablePath() }
        for index in 0 ..< count {
            let position = CGFloat(index + 1) / CGFloat(count + 1)
            let x = margin + width * position
            let y = start + 2.0 * drape * position * (1.0 - position)
            paths[index % paths.count].addEllipse(in: CGRect(x: x - 1.6, y: y, width: 3.2, height: 3.9))
        }
        for (index, lamp) in self.lamps.enumerated() {
            lamp.path = paths[index]
            lamp.fillColor = UIColor(rgb: colors[index]).withAlphaComponent(0.55).cgColor
        }
        CATransaction.commit()
    }
}
