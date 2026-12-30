#if canImport(UIKit)
import UIKit

/// Changes only the opacity of pixels the editor already draws. The caret, selection handles and
/// other paragraphs are separate views. There is no copy of the user's text or temporary attribute.
@available(iOS 13.0, *)
@MainActor
final class RichTypedGlyphFade: NSObject {
    private(set) weak var host: UIView?
    private let mask = CAShapeLayer()

    init?(host: UIView, rect: CGRect) {
        let hole = host.bounds.intersection(rect)
        guard !hole.isNull, !hole.isEmpty, host.layer.mask == nil else { return nil }
        self.host = host
        super.init()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let path = UIBezierPath(rect: host.bounds)
        path.append(UIBezierPath(rect: hole))
        mask.frame = host.bounds
        mask.path = path.cgPath
        mask.fillRule = .evenOdd
        mask.fillColor = UIColor.white.cgColor
        let reveal = CALayer()
        reveal.frame = hole
        reveal.backgroundColor = UIColor.white.cgColor
        mask.addSublayer(reveal)
        host.layer.mask = mask
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.12
        fade.toValue = 1.0
        fade.duration = 0.20
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        reveal.add(fade, forKey: "KyoTypedGlyphFade")
        CATransaction.commit()
        for name in [UIAccessibility.reduceMotionStatusDidChangeNotification, UIAccessibility.voiceOverStatusDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(accessibilityChanged(_:)), name: name, object: nil)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + fade.duration) { [weak self] in self?.cancel() }
    }

    @objc private func accessibilityChanged(_ notification: Notification) { cancel() }

    func cancel() {
        NotificationCenter.default.removeObserver(self)
        if let host, host.layer.mask === mask {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            host.layer.mask = nil
            CATransaction.commit()
        }
        self.host = nil
    }
}

@available(iOS 13.0, *)
extension DocumentCanvasView {
    func showCommittedGlyph(_ text: String, at start: Int, previousSize: Int) {
        guard !UIAccessibility.isReduceMotionEnabled, !UIAccessibility.isVoiceOverRunning,
              window != nil, markedRange == nil, anchor == head,
              text.utf16.prefix(33).count <= 32, text.count == 1, text != "\u{fffc}",
              !text.unicodeScalars.allSatisfy({ CharacterSet.whitespacesAndNewlines.contains($0) || CharacterSet.controlCharacters.contains($0) })
        else { return }
        let length = text.utf16.count
        guard length == documentSize - previousSize, head == start + length,
              isBodyParagraphPosition(start),
              let box = activeStack(at: start)?.box as? BlockBox,
              let view = blockViews[box.id], view.box === box else { return }
        let storage = box.layout.attributedString
        let local = start - box.textStart
        let range = NSRange(location: local, length: length)
        guard local >= 0, local + length <= storage.length else { return }
        let string = storage.string as NSString
        guard string.rangeOfComposedCharacterSequence(at: local) == range, string.substring(with: range).utf16.elementsEqual(text.utf16),
              storage.attribute(.rtSpoiler, at: local, effectiveRange: nil) == nil,
              storage.attribute(.attachment, at: local, effectiveRange: nil) == nil else { return }
        let rects = box.layout.selectionRects(start: local, end: local + length)
        guard rects.count == 1 else { return }
        // Some shaping engines map two graphemes to one ligature. Never dim that shared
        // area: a mask cannot selectively repaint half of a glyph safely.
        for adjacent in [local - 1, local + length] where adjacent >= 0 && adjacent < storage.length {
            let neighbor = string.rangeOfComposedCharacterSequence(at: adjacent)
            let neighborRects = box.layout.selectionRects(start: neighbor.location, end: NSMaxRange(neighbor))
            if neighborRects.contains(where: { !rects[0].intersection($0).isEmpty }) { return }
        }
        let rect = rects[0].offsetBy(dx: box.textOrigin.x - box.blockViewFrame.minX, dy: box.textOrigin.y - box.blockViewFrame.minY)
        typedGlyphFade = RichTypedGlyphFade(host: view, rect: rect)
    }
}
#endif
