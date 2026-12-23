import UIKit
import XCTest
@testable import ChatInputTextNode

final class KyoTypedCharacterFadeTests: XCTestCase {
    func testFadeTracksCommittedGraphemesNotOldTextOrIMEComposition() {
        func insertion(_ typed: String, at caret: Int, in length: Int, result: String, selectedLength: Int = 0) -> NSRange? {
            let range = NSRange(location: caret, length: selectedLength)
            return KyoTypedCharacterInsertion(replacement: typed, range: range, selection: range, oldLength: length)?.committedRange(in: result as NSString)
        }
        XCTAssertEqual(insertion("👋🏽", at: 2, in: 3, result: "😀👋🏽x"), NSRange(location: 2, length: 4))
        XCTAssertEqual(insertion("ح", at: 1, in: 2, result: "احج"), NSRange(location: 1, length: 1))
        XCTAssertEqual(insertion("Б", at: 0, in: 0, result: "Б"), NSRange(location: 0, length: 1))
        XCTAssertNil(insertion("\u{301}", at: 1, in: 1, result: "e\u{301}"), "never repaint the preceding character")
        XCTAssertNil(insertion("е", at: 0, in: 1, result: "е", selectedLength: 1))
        XCTAssertNil(insertion("е", at: 1, in: 1, result: "ат"), "the editor committed a different change")
        for value in ["", "ab", " ", "\n", "\r\n", "\u{fffc}"] {
            XCTAssertNil(insertion(value, at: 1, in: 1, result: "A" + value))
        }
    }

    @MainActor private func composer(_ enabled: Bool, in surface: UIView) -> ChatInputTextView {
        let view = ChatInputTextView(disableTiling: true)
        view.frame = CGRect(x: 0, y: 0, width: 240, height: 80)
        surface.addSubview(view)
        view.textContainer.size = view.bounds.size
        view.isTypedCharacterFadeEnabled = { enabled }
        let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedSystemFont(ofSize: 24, weight: .regular), .foregroundColor: UIColor.black]
        view.attributedText = NSAttributedString(string: "A", attributes: attributes)
        view.selectedRange = NSRange(location: 1, length: 0)
        view.typingAttributes = attributes
        return view
    }

    /// Draw exactly this character with the same NSLayoutManager that the message entry field uses.
    @MainActor private func ink(_ view: ChatInputTextView, _ index: Int) throws -> Int {
        let manager = view.layoutManager
        manager.ensureLayout(for: view.textContainer)
        let glyphs = manager.glyphRange(forCharacterRange: NSRange(location: index, length: 1), actualCharacterRange: nil)
        let w = 240, h = 80
        let context = try XCTUnwrap(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.translateBy(x: 0, y: CGFloat(h))
        context.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(context)
        manager.drawGlyphs(forGlyphRange: glyphs, at: CGPoint(x: 8, y: 8))
        UIGraphicsPopContext()
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return stride(from: 3, to: w * h * 4, by: 4).reduce(0) { $0 + Int(bytes[$1]) }
    }

    @MainActor func testKeyboardInsertionFadesOnlyTheNewGlyphWithoutChangingTheDraft() throws {
        let surface = try kyoComposerTestSurface()
        let stock = self.composer(false, in: surface)
        defer { stock.removeFromSuperview() }
        XCTAssertTrue(stock.becomeFirstResponder())
        stock.insertText("Б")
        let animated = self.composer(true, in: surface)
        defer {
            animated.resignFirstResponder()
            animated.removeFromSuperview()
        }
        XCTAssertTrue(animated.becomeFirstResponder())
        var time: CFTimeInterval = 10
        animated.typedCharacterFadeClock = { time }
        animated.insertText("Б")
        XCTAssertEqual(animated.textStorage.string, "AБ")
        XCTAssertEqual(animated.selectedRange, stock.selectedRange)
        XCTAssertEqual(animated.textStorage, stock.textStorage)
        let stockInk = try self.ink(stock, 1)
        XCTAssertGreaterThan(stockInk, 0)
        XCTAssertEqual(try self.ink(animated, 0), try self.ink(stock, 0), "the previous character must not fade")
        let faded = try self.ink(animated, 1)
        XCTAssertGreaterThan(faded, 0)
        XCTAssertLessThan(faded, stockInk / 2, "the actual new glyph, not a duplicate drawn over it, must be dimmer")

        time += 0.08
        let mid = try self.ink(animated, 1)
        XCTAssertGreaterThan(mid, faded)
        XCTAssertLessThan(mid, stockInk)
        time += 0.20
        XCTAssertEqual(try self.ink(animated, 1), stockInk)
    }

    @MainActor func testReplacementAndBulkInsertLeaveOriginalInkAndSelection() throws {
        let surface = try kyoComposerTestSurface()
        let stock = self.composer(false, in: surface)
        let animated = self.composer(true, in: surface)
        defer {
            animated.resignFirstResponder()
            animated.removeFromSuperview()
            stock.removeFromSuperview()
        }
        for field in [stock, animated] {
            XCTAssertTrue(field.becomeFirstResponder())
            field.selectedRange = NSRange(location: 0, length: 1)
            field.insertText("Ж")
            field.insertText("Test")
        }
        XCTAssertEqual(animated.textStorage.string, "ЖTest")
        XCTAssertEqual(animated.selectedRange, stock.selectedRange)
        XCTAssertEqual(try self.ink(animated, 4), try self.ink(stock, 4))
        XCTAssertEqual(animated.textStorage, stock.textStorage)
    }
}
