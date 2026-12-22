import AsyncDisplayKit
import ChatMessageTextBubbleContentNode
import InteractiveTextComponent
import UIKit
import XCTest

/// Component tests, not a logged-in chat. Use the same content node, glyph layout
/// and animation entry point as a message row; never substitute a label.
final class KyoTextArrivalRenderingTests: XCTestCase {
    private let arrivalKey = "KyoGram.textArrival"

    @MainActor
    private func content(text: String = "Проверка появления текста") throws -> (ChatMessageTextBubbleContentNode, ChatMessageTextBubbleContentNode.ContainerNode, InteractiveTextNode) {
        let row = ChatMessageTextBubbleContentNode()
        let container = try XCTUnwrap(row.subnodes?.compactMap { $0 as? ChatMessageTextBubbleContentNode.ContainerNode }.first)
        let glyphs = try XCTUnwrap(container.subnodes?.compactMap { $0 as? InteractiveTextNode }.first)
        let (layout, apply) = InteractiveTextNode.asyncLayout(glyphs)(InteractiveTextNodeLayoutArguments(
            attributedString: NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 16)]),
            maximumNumberOfLines: 0, truncationType: .end, constrainedSize: CGSize(width: 220, height: 100)
        ))
        XCTAssertTrue(apply(.init(animation: .None, spoilerTextColor: .black, spoilerEffectColor: .gray,
                                  areContentAnimationsEnabled: true, spoilerExpandRect: nil)) === glyphs)
        let bounds = CGRect(origin: .zero, size: layout.size)
        XCTAssertFalse(bounds.isEmpty)
        row.frame = bounds
        container.frame = bounds
        glyphs.frame = bounds
        return (row, container, glyphs)
    }

    @MainActor
    func testRealComposerFlightRevealsItsSharedTextSurfaceOnlyWhenEnabled() throws {
        for text in ["Hi", "Line one\nLine two"] {
            for enabled in [false, true] {
                let (row, container, _) = try self.content(text: text)
                let snapshot = UIView(frame: row.bounds)
                row.animateFrom(sourceView: snapshot, scrollOffset: 0, widthDifference: 0,
                                transition: .init(horizontal: .immediate, vertical: .immediate),
                                smoothTextArrival: enabled)
                let group = container.layer.animation(forKey: self.arrivalKey) as? CAAnimationGroup
                if enabled {
                    let effects = try XCTUnwrap(group?.animations).compactMap { $0 as? CABasicAnimation }
                    XCTAssertTrue(effects.contains { $0.keyPath == "transform.translation.y" && $0.isAdditive })
                    XCTAssertTrue(effects.contains { $0.keyPath == "opacity" })
                } else {
                    XCTAssertNil(group)
                }
                XCTAssertEqual(container.layer.opacity, 1)
            }
        }
    }

    @MainActor
    func testConfiguredButDetachedTextCannotStartAnArrival() throws {
        let (row, container, _) = try self.content()
        _ = row.view
        XCTAssertNil(row.view.window)
        XCTAssertFalse(row.animateAstroTextArrival())
        XCTAssertNil(container.layer.animation(forKey: self.arrivalKey))
    }

    @MainActor
    func testOffscreenRowsClearOnlyTheirOwnArrivalEvenBeforeRemoval() throws {
        let (row, container, _) = try self.content()
        // The visibility callback can precede view removal both in ListView and
        // CoreList. Seed two independently keyed animations so cancellation is
        // exercised on simulator hosts with or without a foreground window scene.
        let otherKey = "test.independentTransition"
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 0.1
        animation.toValue = 1.0
        animation.duration = 2.0
        container.layer.add(animation, forKey: otherKey)
        row.visibility = .visible(1.0, row.bounds)
        container.layer.add(animation, forKey: self.arrivalKey)
        row.visibility = .visible(0.0, .zero)
        XCTAssertNil(container.layer.animation(forKey: self.arrivalKey))
        XCTAssertNotNil(container.layer.animation(forKey: otherKey))

        row.visibility = .visible(1.0, row.bounds)
        container.layer.add(animation, forKey: self.arrivalKey)
        row.visibility = .none
        XCTAssertNil(container.layer.animation(forKey: self.arrivalKey))
        XCTAssertNotNil(container.layer.animation(forKey: otherKey))
    }

    @MainActor
    func testVisibleLaidOutGlyphsRiseAndFadeWithoutMutatingTheirFinalGeometry() throws {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else {
            throw XCTSkip("No foreground window scene in the XCTest host; this is not an on-screen rendering verification")
        }
        let window = UIWindow(windowScene: scene)
        let host = UIViewController()
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        let (row, container, _) = try self.content()
        host.view.addSubview(row.view)
        row.visibility = .visible(1.0, row.bounds)
        XCTAssertTrue(row.view.window === window)
        let layer = container.layer
        let opacity = layer.opacity, position = layer.position, transform = layer.transform
        XCTAssertTrue(row.animateAstroTextArrival())
        let group = try XCTUnwrap(layer.animation(forKey: self.arrivalKey) as? CAAnimationGroup)
        let movements = (group.animations ?? []).compactMap { $0 as? CABasicAnimation }
        let rise = try XCTUnwrap(movements.first { $0.keyPath == "transform.translation.y" })
        let fade = try XCTUnwrap(movements.first { $0.keyPath == "opacity" })
        XCTAssertTrue(rise.isAdditive)
        XCTAssertGreaterThan(try XCTUnwrap(rise.fromValue as? NSNumber).doubleValue, 0)
        XCTAssertEqual(try XCTUnwrap(rise.toValue as? NSNumber).doubleValue, 0)
        XCTAssertLessThan(try XCTUnwrap(fade.fromValue as? NSNumber).floatValue, opacity)
        XCTAssertEqual(try XCTUnwrap(fade.toValue as? NSNumber).floatValue, opacity)
        XCTAssertGreaterThan(group.duration, 0)
        XCTAssertEqual(layer.opacity, opacity)
        XCTAssertEqual(layer.position, position)
        XCTAssertTrue(CATransform3DEqualToTransform(layer.transform, transform))
        row.cancelAstroTextArrival()
        XCTAssertNil(layer.animation(forKey: self.arrivalKey))
        XCTAssertEqual(layer.opacity, opacity)
    }
}
