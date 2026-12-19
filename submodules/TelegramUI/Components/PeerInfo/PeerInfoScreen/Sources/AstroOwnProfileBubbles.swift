import Foundation
import UIKit
import AccountContext
import AstroSettings
import SwiftSignalKit

/// The profile banner's ordinary view, with a window-change callback that fires even
/// when reattachment/detachment does not cause a profile layout pass.
final class AstroProfileBubbleBackdropView: UIView {
    var windowChanged: (() -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        self.windowChanged?()
    }
}

/// Compositor-only decorations behind the avatar. This object exists only while
/// the My Profile screen is presented; it never handles input or media.
final class AstroOwnProfileBubbles {
    private let accountRecordId: Int64
    private weak var backdrop: AstroProfileBubbleBackdropView?
    private weak var observedWindow: UIWindow?
    private weak var observedScene: UIWindowScene?
    private var hostActivity = AstroProfileBubbleHostActivity()
    private var container: CALayer?
    private var bubbles: [CALayer] = []
    private var observers: [NSObjectProtocol] = []
    private let appState = MetaDisposable()
    private var primaryActiveAndUnlocked = false
    private var appReduceMotion = false
    private var region: CGRect?
    private var tint: UIColor?

    init(context: AccountContext, backdrop: AstroProfileBubbleBackdropView) {
        self.accountRecordId = context.account.id.int64
        self.backdrop = backdrop
        backdrop.windowChanged = { [weak self] in self?.reconcile() }
        self.synchronizeHost()
        let names: [Notification.Name] = [
            AstroProfilePreferences.decorationDidChange,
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
        let center = NotificationCenter.default
        for name in [UIWindow.didBecomeHiddenNotification, UIWindow.didBecomeVisibleNotification] {
            self.observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let self, let window = note.object as? UIWindow, self.backdrop?.window === window else { return }
                self.synchronizeHost()
                self.hostActivity.setWindowVisible(note.name == UIWindow.didBecomeVisibleNotification)
                self.reconcile()
            })
        }
        for name in [UIScene.willDeactivateNotification, UIScene.didEnterBackgroundNotification, UIScene.didDisconnectNotification, UIScene.didActivateNotification] {
            self.observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let self, let scene = note.object as? UIWindowScene, self.backdrop?.window?.windowScene === scene else { return }
                self.synchronizeHost()
                self.hostActivity.setSceneActive(note.name == UIScene.didActivateNotification)
                self.reconcile()
            })
        }
        let accountRecordId = context.account.id.int64
        let isPrimary = context.sharedContext.activeAccountsWithInfo |> map { $0.primary?.int64 == accountRecordId } |> distinctUntilChanged
        let isActive = combineLatest(context.sharedContext.applicationBindings.applicationInForeground, context.sharedContext.applicationBindings.applicationIsActive) |> map { $0 && $1 } |> distinctUntilChanged
        self.appState.set((combineLatest(
            isPrimary,
            isActive,
            context.sharedContext.appLockContext.isPasscodeLocked,
            context.sharedContext.presentationData |> map { $0.reduceMotion } |> distinctUntilChanged
        )
        |> deliverOnMainQueue).startStrict(next: { [weak self] primary, active, locked, appReduceMotion in
            guard let self else { return }
            self.primaryActiveAndUnlocked = primary && active && !locked
            self.appReduceMotion = appReduceMotion
            self.reconcile()
        }))
    }

    deinit {
        self.appState.dispose()
        for observer in self.observers {
            NotificationCenter.default.removeObserver(observer)
        }
        self.remove()
    }

    func update(region: CGRect?, tint: UIColor?) {
        guard self.region != region || self.tint != tint else { return }
        self.region = region
        self.tint = tint
        self.reconcile()
    }

    private func remove() {
        for bubble in self.bubbles {
            bubble.removeAllAnimations()
        }
        self.container?.removeFromSuperlayer()
        self.container = nil
        self.bubbles.removeAll()
    }

    private func synchronizeHost() {
        let window = self.backdrop?.window
        let scene = window?.windowScene
        guard self.observedWindow !== window || self.observedScene !== scene else { return }
        self.observedWindow = window
        self.observedScene = scene
        self.hostActivity.reset(windowVisible: window?.isHidden == false, sceneActive: scene?.activationState == .foregroundActive)
        self.remove()
    }

    private func reconcile() {
        self.synchronizeHost()
        let thermal = ProcessInfo.processInfo.thermalState
        let powerPrefersStill = ProcessInfo.processInfo.isLowPowerModeEnabled || thermal == .serious || thermal == .critical || AstroPowerPreferences()[.cap60]
        let accessibilityPrefersStill = self.appReduceMotion || UIAccessibility.isReduceMotionEnabled || UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled
        guard let backdrop = self.backdrop, let window = backdrop.window, let scene = window.windowScene,
              self.hostActivity.allowsMotion(currentWindowVisible: !window.isHidden, currentSceneActive: scene.activationState == .foregroundActive),
              let tint = self.tint, let region = self.region,
              region.origin.x.isFinite, region.origin.y.isFinite,
              AstroProfilePreferences().playsOwnProfileBubbles(accountRecordId: self.accountRecordId, ownVisibleProfile: true, primaryActiveAndUnlocked: self.primaryActiveAndUnlocked, accessibilityPrefersStill: accessibilityPrefersStill, powerPrefersStill: powerPrefersStill) else {
            self.remove()
            return
        }
        let frames = AstroProfilePreferences.floatingBubbleLayout(size: region.size)
        guard !frames.isEmpty else {
            self.remove()
            return
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let container: CALayer
        if let current = self.container {
            container = current
        } else {
            container = CALayer()
            container.zPosition = 1.0 // Above the native cover, inside its already-clipped backdrop.
            container.masksToBounds = true
            backdrop.layer.addSublayer(container)
            self.container = container
        }
        container.frame = region
        for (index, frame) in frames.enumerated() {
            let bubble: CALayer
            if self.bubbles.indices.contains(index) {
                bubble = self.bubbles[index]
            } else {
                bubble = CALayer()
                bubble.borderWidth = 1.0
                container.addSublayer(bubble)
                self.bubbles.append(bubble)
                let drift = CABasicAnimation(keyPath: "transform.translation.y")
                drift.fromValue = 0.0
                drift.toValue = index.isMultiple(of: 2) ? -6.0 : 6.0
                drift.duration = 4.8 + Double(index) * 0.73
                drift.autoreverses = true
                drift.repeatCount = .infinity
                drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                bubble.add(drift, forKey: "AstroGram.profileBubbleDrift")
            }
            bubble.frame = frame
            bubble.cornerRadius = frame.width * 0.5
            bubble.borderColor = tint.withAlphaComponent(0.24).cgColor
            bubble.backgroundColor = tint.withAlphaComponent(0.045).cgColor
        }
        CATransaction.commit()
    }
}
