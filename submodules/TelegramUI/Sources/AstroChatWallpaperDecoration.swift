import Foundation
import UIKit
import AccountContext
import AstroSettings
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

/// A compositor-only backdrop. It doesn't redraw bubble masks or sample photos,
/// and its one animation and layer are removed offscreen.
final class AstroChatWallpaperDecoration {
    private let accountId: Int64
    private weak var wallpaperLayer: CALayer?
    private var glow: CAGradientLayer?
    private var observers: [NSObjectProtocol] = []
    private let applicationState = MetaDisposable()
    private var focused = false
    private var foregroundActiveAndUnlocked = false
    private var appReduceMotion = false
    private var compatibleWallpaper = false
    private var size = CGSize.zero
    private var currentTint: UIColor?

    init(context: AccountContext, wallpaperLayer: CALayer) {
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
        self.glow?.removeFromSuperlayer()
    }

    func setFocused(_ value: Bool) {
        guard value != self.focused else { return }
        self.focused = value
        self.reconcile()
    }

    func update(size: CGSize, wallpaper: TelegramWallpaper, theme: PresentationTheme) {
        let compatible: Bool
        switch wallpaper {
        case .color, .gradient: compatible = true
        default: compatible = false
        }
        let tint = theme.list.itemAccentColor.withAlphaComponent(theme.overallDarkAppearance ? 0.13 : 0.08)
        if self.size != size || self.compatibleWallpaper != compatible || self.currentTint != tint {
            self.size = size
            self.compatibleWallpaper = compatible
            self.currentTint = tint
            self.reconcile()
        }
    }

    private func reconcile() {
        let accessibilityPrefersStill = self.appReduceMotion || UIAccessibility.isReduceMotionEnabled || UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled
        let thermal = ProcessInfo.processInfo.thermalState
        let powerPrefersStill = ProcessInfo.processInfo.isLowPowerModeEnabled || thermal == .serious || thermal == .critical || AstroPowerPreferences()[.cap60]
        guard let wallpaperLayer = self.wallpaperLayer, let tint = self.currentTint,
              self.size.width.isFinite, self.size.height.isFinite,
              self.size.width > 0.0, self.size.height > 0.0,
              AstroChatEffectsPreferences.shared.playsWallpaperGlow(accountId: self.accountId, compatibleWallpaper: self.compatibleWallpaper, visibleAndActive: self.focused && self.foregroundActiveAndUnlocked, accessibilityPrefersStill: accessibilityPrefersStill, powerPrefersStill: powerPrefersStill) else {
            self.glow?.removeAllAnimations()
            self.glow?.removeFromSuperlayer()
            self.glow = nil
            return
        }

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
