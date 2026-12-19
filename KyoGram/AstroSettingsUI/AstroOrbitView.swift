import UIKit
import Display

/// This view projects a tiny 3D mesh, rather than transforming a pre-rendered
/// image. Clock ticks exist only while this artwork can actually be seen.
final class AstroOrbitView: UIView {
    var dark = false { didSet { if self.dark != oldValue { self.setNeedsDisplay() } } }
    var inViewport = false { didSet { if self.inViewport != oldValue { self.reconcile() } } }
    var screenAllowsMotion = false { didSet { if self.screenAllowsMotion != oldValue { self.reconcile() } } }

    private var link: CADisplayLink?
    private var clock = AstroOrbitClock()
    private var observers: [NSObjectProtocol] = []
    private var appSuspended = false
    private var sceneSuspended = false
    private var protectionSuspended = false
    private var colors: [UInt32: UIColor] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isOpaque = false
        self.backgroundColor = .clear
        self.isUserInteractionEnabled = false
        self.isAccessibilityElement = false
        self.contentMode = .redraw

        let center = NotificationCenter.default
        for name in [UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification, UIApplication.protectedDataWillBecomeUnavailableNotification, UIScene.willDeactivateNotification, UIScene.didEnterBackgroundNotification] {
            self.observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in self?.suspend(note) })
        }
        for name in [UIApplication.didBecomeActiveNotification, UIApplication.protectedDataDidBecomeAvailableNotification, UIScene.didActivateNotification, UIAccessibility.reduceMotionStatusDidChangeNotification, .NSProcessInfoPowerStateDidChange, ProcessInfo.thermalStateDidChangeNotification] {
            self.observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in self?.refresh(note) })
        }
        for name in [UIWindow.didBecomeHiddenNotification, UIWindow.didBecomeVisibleNotification] {
            self.observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let self, let window = note.object as? UIWindow, self.window === window else { return }
                if note.name == UIWindow.didBecomeHiddenNotification {
                    self.stop()
                } else {
                    self.reconcile()
                }
            })
        }
    }

    required init?(coder: NSCoder) { return nil }

    deinit {
        self.link?.invalidate()
        for token in self.observers { NotificationCenter.default.removeObserver(token) }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        self.sceneSuspended = self.window?.windowScene?.activationState != .foregroundActive
        self.reconcile()
    }

    private func belongsToWindow(_ note: Notification) -> Bool {
        guard let scene = note.object as? UIScene else { return true }
        return self.window?.windowScene === scene
    }

    private func suspend(_ note: Notification) {
        guard self.belongsToWindow(note) else { return }
        switch note.name {
        case UIApplication.protectedDataWillBecomeUnavailableNotification: self.protectionSuspended = true
        case UIScene.willDeactivateNotification, UIScene.didEnterBackgroundNotification: self.sceneSuspended = true
        default: self.appSuspended = true
        }
        self.stop()
    }

    private func refresh(_ note: Notification) {
        guard self.belongsToWindow(note) else { return }
        switch note.name {
        case UIApplication.protectedDataDidBecomeAvailableNotification: self.protectionSuspended = false
        case UIApplication.didBecomeActiveNotification: self.appSuspended = false
        case UIScene.didActivateNotification: self.sceneSuspended = false
        default: break
        }
        self.reconcile()
    }

    private func reconcile() {
        let app = UIApplication.shared
        let thermal = ProcessInfo.processInfo.thermalState
        let visible = self.inViewport && self.screenAllowsMotion && self.window?.isHidden == false
        let live = !self.appSuspended && !self.sceneSuspended && !self.protectionSuspended
            && self.window?.windowScene?.activationState == .foregroundActive && app.applicationState == .active && app.isProtectedDataAvailable
        let allowsDecoration = !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled && thermal != .serious && thermal != .critical
        let allowed = visible && live && allowsDecoration
        guard allowed else { self.stop(); return }
        guard self.link == nil else { return }
        let target = AstroOrbitFrameTarget(self)
        let link = CADisplayLink(target: target, selector: #selector(AstroOrbitFrameTarget.tick(_:)))
        link.preferredFramesPerSecond = 20
        self.link = link
        link.add(to: .main, forMode: .common)
    }

    private func stop() {
        self.link?.invalidate()
        self.link = nil
        self.clock.pause()
    }

    fileprivate func advance(_ displayLink: CADisplayLink) {
        guard self.link === displayLink else { return }
        if self.clock.advance(displayLink.timestamp) { self.setNeedsDisplay() }
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), self.bounds.width > 0, self.bounds.height > 0 else { return }
        let scale = min(self.bounds.width / 132, self.bounds.height / 100)
        context.translateBy(x: (self.bounds.width - 132 * scale) / 2, y: (self.bounds.height - 100 * scale) / 2)
        context.scaleBy(x: scale, y: scale)
        for face in AstroOrbitGeometry.frame(angle: self.clock.angle) {
            guard let first = face.points.first else { continue }
            let rgb = AstroOrbitGeometry.palette(face.material, shade: face.shade, dark: self.dark)
            let color: UIColor
            if let cached = self.colors[rgb] { color = cached }
            else { color = UIColor(rgb: rgb); self.colors[rgb] = color }
            context.setFillColor(color.cgColor)
            context.beginPath()
            context.move(to: CGPoint(x: first.x, y: first.y))
            for p in face.points.dropFirst() { context.addLine(to: CGPoint(x: p.x, y: p.y)) }
            context.closePath()
            context.fillPath()
        }
    }
}

private final class AstroOrbitFrameTarget: NSObject {
    private weak var view: AstroOrbitView?

    init(_ view: AstroOrbitView) { self.view = view }

    @objc func tick(_ link: CADisplayLink) {
        guard let view else { link.invalidate(); return }
        view.advance(link)
    }
}
