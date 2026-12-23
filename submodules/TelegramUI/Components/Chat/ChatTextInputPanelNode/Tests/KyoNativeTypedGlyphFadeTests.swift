import UIKit
import XCTest
import RichTextEditorCore
import RichTextEditorUIKit

final class KyoNativeTypedGlyphFadeTests: XCTestCase {
    @MainActor private func walk(_ view: UIView) -> [UIView] {
        [view] + view.subviews.flatMap { walk($0) }
    }

    /// Drive UIKeyInput on the actual editor canvas, through the same relayout callbacks used by the composer.
    @MainActor func testNativeKeyboardRevealsOnlyTheCommittedGrapheme() throws {
        let surface = try kyoComposerTestSurface()
        let editor = RichTextEditorView(frame: CGRect(x: 0, y: 0, width: 320, height: 96))
        surface.addSubview(editor)
        defer {
            editor.endEditing(true)
            editor.removeFromSuperview()
        }
        editor.document = Document(blocks: [.paragraph(ParagraphBlock(id: BlockID("p"), runs: [TextRun(text: "А")]))])
        editor.onChange = { [weak editor] in
            guard let editor else { return }
            editor.update(size: editor.bounds.size, insets: .zero)
        }
        editor.onCaretRevealNeeded = { [weak editor] in
            guard let editor else { return }
            editor.update(size: editor.bounds.size, insets: .zero, contentMargins: .zero, scrollIndicatorInsets: nil, caretReveal: .ifNeeded(.immediate))
        }
        editor.moveCaretToDocumentEnd()
        editor.layoutIfNeeded()
        XCTAssertTrue(editor.becomeFirstResponder(), "the hosted editor must acquire keyboard focus")
        let input = try XCTUnwrap(walk(editor).first(where: { $0.isFirstResponder }) as? UITextInput)
        func mask() -> CALayer? {
            walk(editor).compactMap { $0.layer.mask }.first { mask in
                mask.sublayers?.first?.animation(forKey: "KyoTypedGlyphFade") != nil
            }
        }
        input.insertText("б")
        XCTAssertNil(mask())
        editor.isTypedCharacterFadeEnabled = { true }
        input.insertText("я")
        guard case let .paragraph(block) = editor.document.blocks.first else { return XCTFail("missing paragraph") }
        XCTAssertEqual(block.text, "Абя")
        let m = try XCTUnwrap(mask())
        let revealed = try XCTUnwrap(m.sublayers?.first)
        XCTAssertGreaterThan(revealed.frame.width, 0)
        XCTAssertLessThan(revealed.frame.width, m.bounds.width / 2)
        XCTAssertTrue(input.selectedTextRange?.isEmpty == true)
        NotificationCenter.default.post(name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
        XCTAssertNil(mask(), "changing accessibility removes the transient mask immediately")

        input.insertText("👋🏽")
        XCTAssertNotNil(mask(), "a complete multi-unit grapheme can animate")
        input.insertText("слово")
        XCTAssertNil(mask(), "a bulk insert is not keyboard character animation")
        input.setMarkedText("文", selectedRange: NSRange(location: 1, length: 0))
        XCTAssertNil(mask())
        input.insertText("字")
        XCTAssertNil(mask(), "composition commits, including single-grapheme commits, are unanimated")
        editor.selectAll()
        input.insertText("ж")
        XCTAssertNil(mask(), "replacing a selection never animates the whole paragraph")
        guard case let .paragraph(replaced) = editor.document.blocks.first else { return XCTFail("missing replaced paragraph") }
        XCTAssertEqual(replaced.text, "ж")
    }
}
