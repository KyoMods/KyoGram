import UIKit
import XCTest

final class KyoSettingsSearchFieldUITests: XCTestCase {
    @MainActor
    func testRealFieldRepairsUnreadableDarkThemeAndKeepsLegibleLightThemeColors() {
        func color(_ rgb: UInt32) -> UIColor {
            UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                    green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1)
        }
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 100))
        let list = UIView(frame: root.bounds)
        root.addSubview(list)
        let field = AstroSettingsSearchField(frame: CGRect(x: 16, y: 12, width: 358, height: 44))
        list.addSubview(field)
        field.caption.text = "Поиск"
        // Dark, tinted Telegram panel: the separate NAVIGATION palette supplied
        // black icons and dim text tuned to a different background.
        let darkBase = color(0x16151d)
        root.backgroundColor = darkBase
        list.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        field.backgroundColor = color(0x574259).withAlphaComponent(0.45)
        field.ink = .init(listBackground: darkBase, fallbackBackground: .black, primary: .black,
                          query: UIColor.white.withAlphaComponent(0.25), caption: color(0x8f8f8f), icon: .black)
        field.setNeedsLayout()
        field.layoutIfNeeded()
        XCTAssertEqual(field.textColor, color(0xebebef))
        XCTAssertEqual(field.caption.textColor, color(0xebebef))
        XCTAssertEqual(field.loupe.tintColor, color(0xebebef))

        // Reuse the same settings row as the theme changes; keep a readable
        // transparent color exactly, instead of incorrectly forcing white.
        root.backgroundColor = .white
        list.backgroundColor = UIColor.black.withAlphaComponent(0.15)
        field.backgroundColor = UIColor.black.withAlphaComponent(0.1)
        let original = UIColor.black.withAlphaComponent(0.85)
        field.ink = .init(listBackground: .white, fallbackBackground: .white, primary: .black,
                          query: .black, caption: original, icon: original)
        field.setNeedsLayout()
        field.layoutIfNeeded()
        XCTAssertEqual(field.textColor, UIColor.black)
        XCTAssertEqual(field.caption.textColor, original)
        XCTAssertEqual(field.loupe.tintColor, original)
    }

    @MainActor
    func testFocusMovesTheRealLoupeAndReduceMotionCancelsTheReturnTransition() throws {
        // Test an attached responder: geometry/policy alone cannot distinguish
        // the intended movement from a jump to the same final coordinates.
        // The real app's keyboard/editing callbacks need a live application.
        // An unhosted logic-test process cannot supply one, even if a test
        // constructs a UIWindow(frame:). Use only our foreground host scene.
        func foregroundScene() -> UIWindowScene? {
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive && $0.windows.contains(where: { $0.isKeyWindow }) }
        }
        let deadline = ProcessInfo.processInfo.systemUptime + 5.0
        while foregroundScene() == nil && ProcessInfo.processInfo.systemUptime < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        let scene = try XCTUnwrap(foregroundScene(), "The hosted keyboard test requires an active window scene")
        let previousKey = try XCTUnwrap(scene.windows.first(where: { $0.isKeyWindow }))
        let window = UIWindow(windowScene: scene)
        let host = UIViewController()
        window.rootViewController = host
        let field = AstroSettingsSearchField(frame: CGRect(x: 16, y: 24, width: 350, height: 44))
        field.semanticContentAttribute = .forceLeftToRight
        field.caption.text = "Поиск"
        // Do not open the system keyboard; focus/blur still use UIKit's responder chain.
        field.inputView = UIView(frame: CGRect(x: 0, y: 0, width: 350, height: 1))
        host.view.addSubview(field)
        window.makeKeyAndVisible()
        defer {
            field.resignFirstResponder()
            window.isHidden = true
            previousKey.makeKey()
        }

        func relayout() {
            UIView.performWithoutAnimation {
                field.setNeedsLayout()
                field.layoutIfNeeded()
            }
        }
        let motionKey = "kyogram.search.position"
        let fadeKey = "kyogram.search.opacity"
        relayout()
        CATransaction.flush()
        let centered = field.loupe.layer.position
        XCTAssertNil(field.loupe.layer.animation(forKey: motionKey))
        // Inspect animations on this isolated field without racing their 220 ms
        // lifetime against the simulator's keyboard startup or CI scheduling.
        let localTime = field.layer.convertTime(CACurrentMediaTime(), from: nil)
        field.layer.speed = 0
        field.layer.timeOffset = localTime
        XCTAssertTrue(field.becomeFirstResponder())
        relayout()
        let leading = field.loupe.layer.position
        XCTAssertLessThan(leading.x + 30, centered.x)
        if UIAccessibility.isReduceMotionEnabled {
            XCTAssertNil(field.loupe.layer.animation(forKey: motionKey))
        } else {
            let move = try XCTUnwrap(field.loupe.layer.animation(forKey: motionKey) as? CABasicAnimation)
            let from = try XCTUnwrap((move.fromValue as? NSValue)?.cgPointValue)
            let to = try XCTUnwrap((move.toValue as? NSValue)?.cgPointValue)
            XCTAssertEqual(from.x, centered.x, accuracy: 1)
            XCTAssertEqual(to, leading)
            XCTAssertGreaterThan(move.duration, 0)
            XCTAssertNotNil(field.caption.layer.animation(forKey: fadeKey))
            // A second list layout must not cancel the in-progress movement.
            relayout()
            XCTAssertNotNil(field.loupe.layer.animation(forKey: motionKey))
        }

        // Change motion preference during the transition; the next layout must
        // clear both in-flight animations and restore the centered empty field.
        field.reduceMotion = { true }
        XCTAssertTrue(field.resignFirstResponder())
        relayout()
        XCTAssertEqual(field.loupe.layer.position, centered)
        XCTAssertEqual(field.caption.alpha, 1)
        XCTAssertNil(field.loupe.layer.animation(forKey: motionKey))
        XCTAssertNil(field.caption.layer.animation(forKey: fadeKey))
    }
}
