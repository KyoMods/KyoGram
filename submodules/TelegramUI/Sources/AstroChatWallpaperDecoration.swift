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
    private var glowPlayback = AstroWallpaperGlowPlayback()
    private var paletteInput: AstroWallpaperEffectPalette.Input?
    private var palette: AstroWallpaperEffectPalette?
    private var contentStats: WallpaperContentStats?
    private var visibleTop: CGFloat = 0
    private var ornamentVisibleTop: CGFloat = 0
    private var winterMetrics: AstroWallpaperEffectLayout?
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
        |> distinctUntilChanged
        |> deliverOnMainQueue).startStrict(next: { [weak self] contentStats in
            guard let self else { return }
            self.contentStats = contentStats
            let palette = self.paletteInput?.resolve(contentIsDark: contentStats?.isDark, photoBrightness: contentStats?.photoBrightness)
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

    func update(size: CGSize, wallpaper: TelegramWallpaper, theme: PresentationTheme, visibleTop: CGFloat? = nil, ornamentVisibleTop: CGFloat? = nil, ornamentSpaceAvailable: Bool? = nil) {
        if let visibleTop { self.visibleTop = visibleTop }
        if let ornamentVisibleTop { self.ornamentVisibleTop = ornamentVisibleTop }
        let winterMetrics = AstroWallpaperEffectLayout(size: size, visibleTop: self.ornamentVisibleTop)
        let metrics = AstroWallpaperEffectLayout(size: size, visibleTop: self.visibleTop)
        // The wallpaper node owns the asynchronous image and publishes its metadata
        // independently. Decorations never read or sample pixels themselves.
        let input = kyoWallpaperEffectPaletteInput(wallpaper: wallpaper, accent: theme.list.itemAccentColor.rgb, themeIsDark: theme.overallDarkAppearance)
        let ornamentsFit = ornamentSpaceAvailable ?? self.ornamentSpaceAvailable
        guard self.metrics != metrics || self.winterMetrics != winterMetrics || self.paletteInput != input || self.ornamentSpaceAvailable != ornamentsFit else { return }
        self.metrics = metrics
        self.winterMetrics = winterMetrics
        self.ornamentSpaceAvailable = ornamentsFit
        self.paletteInput = input
        self.palette = input.resolve(contentIsDark: self.contentStats?.isDark, photoBrightness: self.contentStats?.photoBrightness)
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
            self.glowPlayback = AstroWallpaperGlowPlayback()
        }

        let mode = AstroWallpaperEffectLayout.winterPresentation(
            enabled: AstroChatEffectsPreferences.shared.isEnabled(.winterWallpaper, accountId: self.accountId),
            visibleAndActive: active && self.ornamentSpaceAvailable,
            preferStill: reduced || power,
            critical: thermal == .critical
        )
        if let metrics = self.winterMetrics, let palette, mode != .hidden {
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
        if !self.glowPlayback.matches(layout: layout, mode: mode) || (mode == .animated && glow.animation(forKey: animationKey) == nil) {
            let frame = self.glowPlayback.update(layout: layout, mode: mode,
                time: glow.convertTime(CACurrentMediaTime(), from: nil),
                presentedPosition: mode == .still ? glow.presentation()?.position : nil)
            glow.bounds = CGRect(origin: .zero, size: layout.glowSize)
            glow.position = frame.position
            guard let beginTime = frame.animationBeginTime else {
                glow.removeAnimation(forKey: animationKey)
                return
            }
            let drift = CABasicAnimation(keyPath: "position")
            drift.fromValue = NSValue(cgPoint: layout.glowStart)
            drift.toValue = NSValue(cgPoint: layout.glowEnd)
            drift.duration = AstroWallpaperGlowClock.driftDuration
            drift.beginTime = beginTime
            drift.autoreverses = true
            drift.repeatCount = .infinity
            drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            glow.add(drift, forKey: animationKey)
        }
    }
}
