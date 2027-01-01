import Foundation
import UIKit
import Display

// KYOGRAM: Apple Music-style karaoke lyrics view with real word/syllable sweep,
// optional word-emulation sweep for line-timed lyrics, instrumental break dots,
// tap-to-seek, and smooth auto-scrolling.

struct KyoLyricsViewStrings: Equatable {
    var searching: String
    var notFound: String
    var instrumental: String
    var retry: String
    var providerCreditFormat: String // e.g. "Lyrics · {0}"
}

private enum KaraokeConstants {
    static let fontSize: CGFloat = 29.0
    static let margin: CGFloat = 26.0
    static let lineGap: CGFloat = 24.0
    static let rowTighten: CGFloat = 2.0
    static let dimAlpha: CGFloat = 0.34
    static let fillEdge: CGFloat = 22.0
    static let lift: CGFloat = 2.5
    static let dimScale: CGFloat = 0.965
    static let anchorFraction: CGFloat = 0.25
    static let topEdgeFade: CGFloat = 0.09
    static let bottomEdgeFade: CGFloat = 0.12
    static let blurPerLine: CGFloat = 1.35
    static let maxBlur: CGFloat = 5.4
    static let backingScale: CGFloat = 0.64
    static let backingAlpha: CGFloat = 0.82
    static let backingGap: CGFloat = 4.0
    static let translationScale: CGFloat = 0.62
    static let translationLitAlpha: CGFloat = 0.62
    static let partGap: CGFloat = 5.0
    static let creditSize: CGFloat = 12.0
    static let creditAlpha: CGFloat = 0.42
    static let restyleFade: TimeInterval = 0.28
    static let browseHoldSeconds: TimeInterval = 3.0
    static let floatMinMs: Double = 700.0
    static let floatLeadMs: Double = 80.0
    static let wholeFade: TimeInterval = 0.32
    static let wholeRiseMs: Double = 850.0
    static let clockSnapMs: Double = 240.0
    static let clockPull: Double = 0.08
    static let sightBehind: CGFloat = 0.5
    static let sightAhead: CGFloat = 0.55
    static let sightSlack: CGFloat = 0.25
    static let blurKeyPath = "filters.gaussianBlur.inputRadius"
    static let mostSung = 6
    static let breakMinMs = 6500
    static let dotShare: CGFloat = 0.46
    static let dotGapShare: CGFloat = 0.26
    static let breakWait: Double = 0.25
    static let breakIn: Double = 0.40
    static let breakFadeIn: Double = 0.16
    static let breathHalf: Double = 4.0
    static let breathLow: Double = 0.85
    static let breathHigh: Double = 1.12
    static let breakOut: Double = 0.35
    static let breakSwell: Double = 1.20
    static let breakSwellShare: Double = 0.35
    static let breakCollapse: Double = 0.50
    static let breakSlack: Double = 0.03
    static let breakEpoch: CFTimeInterval = 1.0
    static let stillFor: CFTimeInterval = 0.1
    static let linesPerFrame = 4
}

private final class KyoKaraokeDisplayLinkProxy: NSObject {
    weak var target: KyoKaraokeLyricsView?

    init(target: KyoKaraokeLyricsView) {
        self.target = target
    }

    @objc func tick() {
        self.target?.handleTick()
    }
}

// MARK: - Word View

private final class KyoKaraokeWordView: UIView {
    let word: KyoLyricsWord
    let litLabel: UILabel
    var offset: CGFloat = 0.0
    var isWholeLine = false
    var riseStart: Double
    var riseEnd: Double

    private let fillMask = CAGradientLayer()
    private var filledCursor: CGFloat = .nan
    private var currentLift: CGFloat = 0.0
    private let rightToLeft: Bool

    init(word: KyoLyricsWord, font: UIFont, rightToLeft: Bool) {
        self.word = word
        self.riseStart = Double(word.startMs)
        self.riseEnd = Double(word.endMs)
        self.rightToLeft = rightToLeft

        let measured = (word.text as NSString).size(withAttributes: [.font: font])
        let size = CGSize(width: ceil(measured.width), height: ceil(font.lineHeight))
        self.litLabel = Self.makeLabel(text: word.text, font: font, color: .white, frame: CGRect(origin: .zero, size: size), rightToLeft: rightToLeft)
        super.init(frame: CGRect(origin: .zero, size: size))
        self.isUserInteractionEnabled = false

        let dimLabel = Self.makeLabel(
            text: word.text,
            font: font,
            color: UIColor.white.withAlphaComponent(KaraokeConstants.dimAlpha),
            frame: self.bounds,
            rightToLeft: rightToLeft
        )
        self.addSubview(dimLabel)

        self.litLabel.isHidden = true
        self.addSubview(self.litLabel)

        let maskWidth = max(1.0, self.bounds.width + KaraokeConstants.fillEdge)
        self.fillMask.colors = [UIColor.white.cgColor, UIColor.white.cgColor, UIColor.clear.cgColor]
        self.fillMask.locations = [0.0, NSNumber(value: Double((maskWidth - KaraokeConstants.fillEdge) / maskWidth)), 1.0]
        self.fillMask.startPoint = CGPoint(x: rightToLeft ? 1.0 : 0.0, y: 0.5)
        self.fillMask.endPoint = CGPoint(x: rightToLeft ? 0.0 : 1.0, y: 0.5)
        self.litLabel.layer.mask = self.fillMask
        self.fillTo(-.greatestFiniteMagnitude)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static func makeLabel(text: String, font: UIFont, color: UIColor, frame: CGRect, rightToLeft: Bool) -> UILabel {
        let label = UILabel(frame: frame)
        label.font = font
        label.textColor = color
        if rightToLeft {
            let style = NSMutableParagraphStyle()
            style.baseWritingDirection = .rightToLeft
            label.attributedText = NSAttributedString(string: text, attributes: [
                .font: font,
                .foregroundColor: color,
                .paragraphStyle: style
            ])
        } else {
            label.text = text
        }
        return label
    }

    func fillTo(_ cursor: CGFloat) {
        let width = self.bounds.width
        let height = self.bounds.height
        let halfEdge = KaraokeConstants.fillEdge * 0.5
        let local = max(-halfEdge, min(width + halfEdge, cursor - self.offset))
        if local == self.filledCursor { return }
        self.filledCursor = local
        let left = self.rightToLeft ? (width - local - halfEdge) : (local - halfEdge - width)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.fillMask.frame = CGRect(x: left, y: -height * 0.5, width: width + KaraokeConstants.fillEdge, height: height * 2.0)
        CATransaction.commit()
    }

    func floatAt(_ ms: Double) {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let span = max(self.riseEnd - self.riseStart, KaraokeConstants.floatMinMs)
        let x = max(0.0, ms - self.riseStart + KaraokeConstants.floatLeadMs) / span * 5.0
        let lift = KaraokeConstants.lift * CGFloat(1.0 - (1.0 + x) * exp(-x))
        if abs(lift - self.currentLift) < 0.05 { return }
        self.currentLift = lift
        self.transform = CGAffineTransform(translationX: 0.0, y: -lift)
    }

    func settle() {
        self.currentLift = 0.0
        self.transform = .identity
    }
}

// MARK: - Fritsch-Carlson Monotone Cubic Sweep

private final class KyoKaraokeSweep {
    private struct Knot {
        var ms: Double
        var x: Double
        var slope: Double
    }

    let words: [KyoKaraokeWordView]
    private var knots: [Knot] = []
    private let isWholeLine: Bool

    init(words: [KyoKaraokeWordView], wholeStartMs: Double?) {
        self.words = words
        if let start = wholeStartMs {
            self.isWholeLine = true
            for word in words {
                word.isWholeLine = true
                word.riseStart = start
                word.riseEnd = start + KaraokeConstants.wholeRiseMs
            }
        } else {
            self.isWholeLine = false
            self.buildKnots()
        }
    }

    private func buildKnots() {
        guard !self.words.isEmpty else { return }
        let halfEdge = Double(KaraokeConstants.fillEdge) * 0.5
        for idx in 0...self.words.count {
            let wordView = self.words[min(idx, self.words.count - 1)]
            let ms = idx < self.words.count ? Double(wordView.word.startMs) : Double(wordView.word.endMs)
            let x: Double
            if idx == 0 {
                x = -halfEdge
            } else if idx < self.words.count {
                x = Double(wordView.offset)
            } else {
                x = Double(wordView.offset + wordView.bounds.width) + halfEdge
            }
            if !self.knots.isEmpty && ms <= self.knots[self.knots.count - 1].ms {
                self.knots[self.knots.count - 1].x = x
                continue
            }
            self.knots.append(Knot(ms: ms, x: x, slope: 0.0))
        }

        func secant(_ i: Int) -> Double {
            let dt = self.knots[i + 1].ms - self.knots[i].ms
            guard dt > 0.0 else { return 0.0 }
            return (self.knots[i + 1].x - self.knots[i].x) / dt
        }

        let count = self.knots.count
        for k in 0..<count {
            let isFirst = k == 0
            let isLast = k + 1 == count
            if isFirst && isLast { break }
            if isFirst || isLast {
                self.knots[k].slope = secant(isFirst ? 0 : k - 1)
                continue
            }
            let before = secant(k - 1)
            let after = secant(k)
            let h0 = self.knots[k].ms - self.knots[k - 1].ms
            let h1 = self.knots[k + 1].ms - self.knots[k].ms
            let weighted = (h0 + h1) > 0.0 ? (before * h1 + after * h0) / (h0 + h1) : 0.0
            self.knots[k].slope = min(min(2.0 * before, 2.0 * after), weighted)
        }
    }

    private func cursorAt(_ ms: Double) -> CGFloat {
        guard !self.knots.isEmpty else { return -.greatestFiniteMagnitude }
        if ms <= self.knots[0].ms { return CGFloat(self.knots[0].x) }
        if self.knots.count == 1 || ms >= self.knots[self.knots.count - 1].ms {
            return CGFloat(self.knots[self.knots.count - 1].x)
        }
        var k = 0
        while k + 1 < self.knots.count && ms >= self.knots[k + 1].ms {
            k += 1
        }
        let a = self.knots[k]
        let b = self.knots[k + 1]
        let h = max(0.001, b.ms - a.ms)
        let u = (ms - a.ms) / h
        let u2 = u * u
        let u3 = u2 * u
        let val = (2.0 * u3 - 3.0 * u2 + 1.0) * a.x
            + (u3 - 2.0 * u2 + u) * h * a.slope
            + (3.0 * u2 - 2.0 * u3) * b.x
            + (u3 - u2) * h * b.slope
        return CGFloat(val)
    }

    func showTime(_ ms: Double) {
        let cursor: CGFloat = self.isWholeLine ? .greatestFiniteMagnitude : self.cursorAt(ms)
        for word in self.words {
            word.fillTo(cursor)
            word.floatAt(ms)
        }
    }
}

// MARK: - Line Layout Helpers

private struct KaraokeWordPlace {
    var x: CGFloat
    var width: CGFloat
    var offset: CGFloat
    var row: Int
}

private struct KaraokeLineLayout {
    var alignsRight: Bool
    var height: CGFloat
    var wordFrames: [CGRect]
    var wordOffsets: [CGFloat]
    var translationFrame: CGRect?
    var backingTop: CGFloat?
}

private struct KaraokeStyle {
    let lyricFont: UIFont
    let translationFont: UIFont

    init(size: CGFloat) {
        self.lyricFont = UIFont.systemFont(ofSize: size, weight: .bold)
        self.translationFont = UIFont.systemFont(ofSize: (size * KaraokeConstants.translationScale).rounded(), weight: .semibold)
    }

    var backingStyle: KaraokeStyle {
        return KaraokeStyle(size: (self.lyricFont.pointSize * KaraokeConstants.backingScale).rounded())
    }
}

private enum KaraokeLayoutEngine {
    static func flowWords(_ words: [KyoLyricsWord], font: UIFont, maxWidth: CGFloat) -> ([KaraokeWordPlace], Int) {
        let space = ceil((" " as NSString).size(withAttributes: [.font: font]).width)
        var places: [KaraokeWordPlace] = []
        places.reserveCapacity(words.count)
        var x: CGFloat = 0.0
        var offset: CGFloat = 0.0
        var row = 0
        for word in words {
            let w = ceil((word.text as NSString).size(withAttributes: [.font: font]).width)
            var lead: CGFloat = (x > 0.0 && !word.joined) ? space : 0.0
            if x > 0.0 && x + lead + w > maxWidth {
                x = 0.0
                lead = 0.0
                row += 1
            }
            x += lead
            offset += lead
            places.append(KaraokeWordPlace(x: x, width: w, offset: offset, row: row))
            x += w
            offset += w
        }
        return (places, words.isEmpty ? 0 : row + 1)
    }

    static func layoutLine(_ line: KyoLyricsLine, width: CGFloat, style: KaraokeStyle, forcedRight: Bool? = nil) -> KaraokeLineLayout {
        let alignsRight = forcedRight ?? KyoLyricsTimingEngine.alignsRight(line)
        let (places, rowCount) = self.flowWords(line.words, font: style.lyricFont, maxWidth: width)
        let lineHeight = ceil(style.lyricFont.lineHeight)
        let rowStep = lineHeight - KaraokeConstants.rowTighten

        var rects: [CGRect] = []
        rects.reserveCapacity(places.count)
        for place in places {
            rects.append(CGRect(x: place.x, y: CGFloat(place.row) * rowStep, width: place.width, height: lineHeight))
        }

        let rtl = KyoLyricsTimingEngine.readsRightToLeft(line.plainText)
        if rtl {
            for idx in rects.indices {
                rects[idx].origin.x = width - rects[idx].maxX
            }
        }
        for r in 0..<rowCount {
            var extent = CGRect.null
            for idx in rects.indices where places[idx].row == r {
                extent = extent.union(rects[idx])
            }
            guard !extent.isNull else { continue }
            let shift = alignsRight ? (width - extent.maxX) : -extent.minX
            if alignsRight ? (shift <= 0.0) : (shift >= 0.0) { continue }
            for idx in rects.indices where places[idx].row == r {
                rects[idx].origin.x += shift
            }
        }

        var y = (rowCount > 0 ? CGFloat(rowCount - 1) * rowStep + lineHeight : 0.0)
        var backingTop: CGFloat?
        if forcedRight == nil, let backing = line.backing, !backing.words.isEmpty {
            let bTop = y + KaraokeConstants.backingGap
            backingTop = bTop
            y = bTop + self.layoutLine(backing, width: width, style: style.backingStyle, forcedRight: alignsRight).height
        }

        var translationFrame: CGRect?
        if forcedRight == nil, let translation = line.translation, !translation.isEmpty {
            y += KaraokeConstants.partGap
            let bounds = (translation as NSString).boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: style.translationFont],
                context: nil
            )
            let rect = CGRect(x: 0.0, y: y, width: width, height: ceil(bounds.height))
            translationFrame = rect
            y = rect.maxY
        }

        return KaraokeLineLayout(
            alignsRight: alignsRight,
            height: y,
            wordFrames: rects,
            wordOffsets: places.map(\.offset),
            translationFrame: translationFrame,
            backingTop: backingTop
        )
    }

    static func computeTops(lines: [KyoLyricsLine], width: CGFloat, style: KaraokeStyle, gap: CGFloat) -> [CGFloat] {
        var tops: [CGFloat] = []
        tops.reserveCapacity(lines.count)
        var top: CGFloat = 0.0
        for line in lines {
            tops.append(top)
            top += self.layoutLine(line, width: width, style: style).height + gap
        }
        return tops
    }
}

// MARK: - Line View

private final class KyoKaraokeLineView: UIView {
    let line: KyoLyricsLine
    let alignsRight: Bool

    private var sweep: KyoKaraokeSweep?
    private var wordViews: [KyoKaraokeWordView] = []
    private var translationLabel: UILabel?
    private var backingView: KyoKaraokeLineView?
    private var generation: UInt = 0
    private var supportsBlur = false

    private var _isActive = false
    var isActive: Bool {
        get { self._isActive }
        set {
            guard newValue != self._isActive else { return }
            self._isActive = newValue
            self.backingView?.isActive = newValue
            self.applyActiveTransition(active: newValue)
        }
    }

    private var _blurRadius: CGFloat = 0.0
    var blurRadius: CGFloat {
        get { self._blurRadius }
        set {
            guard abs(newValue - self._blurRadius) > 0.05 else { return }
            let from: CGFloat
            if let pres = self.layer.presentation()?.value(forKeyPath: KaraokeConstants.blurKeyPath) as? CGFloat {
                from = pres
            } else {
                from = self._blurRadius
            }
            self._blurRadius = newValue
            guard self.supportsBlur else { return }
            self.layer.setValue(newValue as NSNumber, forKeyPath: KaraokeConstants.blurKeyPath)
            if !UIAccessibility.isReduceMotionEnabled {
                let anim = CABasicAnimation(keyPath: KaraokeConstants.blurKeyPath)
                anim.fromValue = from as NSNumber
                anim.toValue = newValue as NSNumber
                anim.duration = 0.55
                anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                self.layer.add(anim, forKey: "kyoLineBlur")
            }
        }
    }

    init(
        line: KyoLyricsLine,
        width: CGFloat,
        style: KaraokeStyle,
        parentRight: Bool? = nil,
        blurred: Bool,
        emulateWords: Bool
    ) {
        self.line = line
        let isBacking = parentRight != nil
        let layout = KaraokeLayoutEngine.layoutLine(line, width: width, style: style, forcedRight: parentRight)
        self.alignsRight = layout.alignsRight
        super.init(frame: CGRect(x: 0.0, y: 0.0, width: width, height: layout.height))

        let rtl = KyoLyricsTimingEngine.readsRightToLeft(line.plainText)
        var views: [KyoKaraokeWordView] = []
        views.reserveCapacity(line.words.count)
        for (idx, word) in line.words.enumerated() where idx < layout.wordFrames.count {
            let wordView = KyoKaraokeWordView(word: word, font: style.lyricFont, rightToLeft: rtl)
            let rect = layout.wordFrames[idx]
            wordView.center = CGPoint(x: rect.midX, y: rect.midY)
            wordView.offset = layout.wordOffsets[idx]
            self.addSubview(wordView)
            views.append(wordView)
        }
        self.wordViews = views

        // Strict timing rule: real word/syllable lines ALWAYS sweep directly; line-level obeys emulateWords.
        let sweepsWords = KyoLyricsTimingEngine.shouldSweepWords(for: line.timing, emulateWords: emulateWords)
        let wholeStart: Double? = sweepsWords ? nil : Double(line.startMs)
        self.sweep = KyoKaraokeSweep(words: views, wholeStartMs: wholeStart)

        if let transFrame = layout.translationFrame, let transText = line.translation {
            let label = UILabel(frame: transFrame)
            label.numberOfLines = 0
            label.font = style.translationFont
            label.textColor = .white
            label.alpha = KaraokeConstants.dimAlpha
            label.textAlignment = self.alignsRight ? .right : .left
            label.text = transText
            self.addSubview(label)
            self.translationLabel = label
        }

        if let bTop = layout.backingTop, let backing = line.backing {
            let bView = KyoKaraokeLineView(
                line: backing,
                width: width,
                style: style.backingStyle,
                parentRight: self.alignsRight,
                blurred: false,
                emulateWords: emulateWords
            )
            bView.alpha = KaraokeConstants.backingAlpha
            bView.frame = CGRect(x: 0.0, y: bTop, width: width, height: bView.bounds.height)
            self.addSubview(bView)
            self.backingView = bView
        }

        if !isBacking {
            self.layer.anchorPoint = CGPoint(x: self.alignsRight ? 1.0 : 0.0, y: 0.5)
            if blurred, !UIAccessibility.isReduceTransparencyEnabled, let filter = CALayer.blur() {
                filter.setValue(0.0 as NSNumber, forKey: "inputRadius")
                self.layer.filters = [filter]
                self.supportsBlur = true
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func applyActiveTransition(active: Bool) {
        self.generation &+= 1
        let gen = self.generation
        if let trans = self.translationLabel {
            UIView.animate(withDuration: active ? 0.3 : 0.5, delay: 0.0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                trans.alpha = active ? KaraokeConstants.translationLitAlpha : KaraokeConstants.dimAlpha
            }
        }
        if active {
            var wholeWords: [KyoKaraokeWordView] = []
            for word in self.wordViews {
                word.layer.removeAllAnimations()
                word.litLabel.layer.removeAllAnimations()
                word.litLabel.alpha = 1.0
                word.litLabel.isHidden = false
                word.fillTo(word.isWholeLine ? .greatestFiniteMagnitude : -.greatestFiniteMagnitude)
                word.settle()
                if word.isWholeLine {
                    wholeWords.append(word)
                }
            }
            if !wholeWords.isEmpty {
                for word in wholeWords {
                    word.litLabel.alpha = 0.0
                }
                UIView.animate(withDuration: KaraokeConstants.wholeFade, delay: 0.0, options: [.curveEaseOut, .allowUserInteraction]) {
                    for word in wholeWords {
                        word.litLabel.alpha = 1.0
                    }
                }
            }
            return
        }

        UIView.animate(
            withDuration: 0.85,
            delay: 0.0,
            usingSpringWithDamping: 1.0,
            initialSpringVelocity: 0.0,
            options: [.allowUserInteraction]
        ) {
            for word in self.wordViews {
                word.settle()
            }
        }
        UIView.animate(withDuration: 0.45, delay: 0.0, options: [.curveEaseOut, .allowUserInteraction]) {
            for word in self.wordViews {
                word.litLabel.alpha = 0.0
            }
        } completion: { [weak self] _ in
            guard let self, self.generation == gen else { return }
            for word in self.wordViews {
                word.fillTo(-.greatestFiniteMagnitude)
                word.litLabel.isHidden = true
                word.litLabel.alpha = 1.0
            }
        }
    }

    func showTime(_ ms: Double) {
        self.sweep?.showTime(ms)
        self.backingView?.showTime(ms)
    }

    func showPlain() {
        for word in self.wordViews {
            word.litLabel.isHidden = false
            word.litLabel.alpha = 0.92
            word.fillTo(.greatestFiniteMagnitude)
        }
        self.translationLabel?.alpha = KaraokeConstants.translationLitAlpha
        self.backingView?.showPlain()
    }
}

// MARK: - Instrumental Break View (•••)

private final class KyoKaraokeBreakView: UIView {
    var alignsRight = false {
        didSet {
            if self.alignsRight != oldValue {
                self.setNeedsLayout()
            }
        }
    }
    var rightToLeft = false

    private let clockLayer = CALayer()
    private let groupLayer = CALayer()
    private var dotLayers: [CALayer] = []
    private var startMs: Int = 0
    private let dotSide: CGFloat
    private let dotGap: CGFloat

    init(font: UIFont) {
        self.dotSide = (font.pointSize * KaraokeConstants.dotShare).rounded()
        self.dotGap = (font.pointSize * KaraokeConstants.dotGapShare).rounded()
        super.init(frame: CGRect(x: 0.0, y: 0.0, width: 0.0, height: ceil(font.lineHeight)))
        self.isUserInteractionEnabled = false

        self.groupLayer.bounds = CGRect(x: 0.0, y: 0.0, width: 3.0 * self.dotSide + 2.0 * self.dotGap, height: self.dotSide)
        for idx in 0..<3 {
            let dot = CALayer()
            dot.frame = CGRect(x: CGFloat(idx) * (self.dotSide + self.dotGap), y: 0.0, width: self.dotSide, height: self.dotSide)
            dot.cornerRadius = self.dotSide * 0.5
            dot.backgroundColor = UIColor.white.cgColor
            dot.opacity = Float(KaraokeConstants.dimAlpha)
            self.groupLayer.addSublayer(dot)
            self.dotLayers.append(dot)
        }
        self.groupLayer.opacity = 0.0
        self.clockLayer.addSublayer(self.groupLayer)
        self.layer.addSublayer(self.clockLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.clockLayer.frame = self.bounds
        let groupSize = self.groupLayer.bounds.size
        let centerX = self.alignsRight ? (self.bounds.width - groupSize.width * 0.5) : (groupSize.width * 0.5)
        self.groupLayer.position = CGPoint(x: centerX, y: self.bounds.height * 0.5)
        CATransaction.commit()
    }

    private static func easeOutExpo(_ p: Double) -> Double {
        if p <= 0.0 { return 0.0 }
        if p >= 1.0 { return 1.0 }
        return 1.0 - pow(2.0, -10.0 * p)
    }

    private static func smoothstep(_ p: Double) -> Double {
        let clamped = max(0.0, min(1.0, p))
        return clamped * clamped * (3.0 - 2.0 * clamped)
    }

    func play(from startMs: Int, to endMs: Int) {
        self.startMs = startMs
        self.groupLayer.removeAllAnimations()
        for dot in self.dotLayers {
            dot.removeAllAnimations()
        }

        let length = max(1.5, Double(endMs - startMs) / 1000.0)
        let exitAt = max(KaraokeConstants.breakWait + KaraokeConstants.breakIn, length - KaraokeConstants.breakCollapse - KaraokeConstants.breakOut)
        let total = exitAt + KaraokeConstants.breakOut
        let reduceMotion = UIAccessibility.isReduceMotionEnabled

        var times: [NSNumber] = []
        var scales: [NSNumber] = []
        var alphas: [NSNumber] = []

        func sample(_ t: Double) {
            let cycle = 2.0 * KaraokeConstants.breathHalf
            let phase = (t + KaraokeConstants.breathHalf - exitAt.truncatingRemainder(dividingBy: cycle) + cycle).truncatingRemainder(dividingBy: cycle)
            let low = (1.0 - cos(.pi * phase / KaraokeConstants.breathHalf)) * 0.5
            var scale = (KaraokeConstants.breathHigh + (KaraokeConstants.breathLow - KaraokeConstants.breathHigh) * low)
                * Self.easeOutExpo((t - KaraokeConstants.breakWait) / KaraokeConstants.breakIn)
            var alpha = max(0.0, min(1.0, (t - KaraokeConstants.breakWait) / KaraokeConstants.breakFadeIn))
            if t >= exitAt {
                let p = (t - exitAt) / KaraokeConstants.breakOut
                let swelling = p <= KaraokeConstants.breakSwellShare
                let eased = Self.smoothstep(swelling ? (p / KaraokeConstants.breakSwellShare) : ((p - KaraokeConstants.breakSwellShare) / (1.0 - KaraokeConstants.breakSwellShare)))
                scale = swelling
                    ? (KaraokeConstants.breathLow + (KaraokeConstants.breakSwell - KaraokeConstants.breathLow) * eased)
                    : (KaraokeConstants.breakSwell * (1.0 - eased))
                alpha = swelling ? 1.0 : (1.0 - eased)
            }
            times.append(NSNumber(value: t / total))
            scales.append(NSNumber(value: reduceMotion ? 1.0 : max(scale, 0.001)))
            alphas.append(NSNumber(value: alpha))
        }

        var t = 0.0
        while t < KaraokeConstants.breakWait + KaraokeConstants.breakIn {
            sample(t)
            t += 0.025
        }
        while t < exitAt {
            sample(t)
            t += 0.2
        }
        while t < total {
            sample(t)
            t += 0.02
        }
        sample(total)

        let scaleAnim = CAKeyframeAnimation(keyPath: "transform.scale")
        scaleAnim.values = scales
        let alphaAnim = CAKeyframeAnimation(keyPath: "opacity")
        alphaAnim.values = alphas
        for anim in [scaleAnim, alphaAnim] {
            anim.keyTimes = times
            anim.duration = total
            anim.beginTime = KaraokeConstants.breakEpoch
            anim.fillMode = .both
            anim.isRemovedOnCompletion = false
            if #available(iOS 15.0, *) {
                anim.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            }
            self.groupLayer.add(anim, forKey: anim.keyPath)
        }

        for idx in self.dotLayers.indices {
            let fill = CABasicAnimation(keyPath: "opacity")
            fill.fromValue = KaraokeConstants.dimAlpha
            fill.toValue = 1.0
            let slot = self.rightToLeft ? (self.dotLayers.count - 1 - idx) : idx
            fill.beginTime = KaraokeConstants.breakEpoch + Double(slot) * exitAt / 3.0
            fill.duration = exitAt / 3.0
            fill.fillMode = .both
            fill.isRemovedOnCompletion = false
            if #available(iOS 15.0, *) {
                fill.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            }
            self.dotLayers[idx].add(fill, forKey: "kyoDotFill")
        }
    }

    func showTime(_ ms: Double, running: Bool, at shownTimestamp: CFTimeInterval) {
        let local = KaraokeConstants.breakEpoch + (ms - Double(self.startMs)) / 1000.0
        let parent = self.layer.convertTime(shownTimestamp, from: nil)
        let stopped = self.clockLayer.speed == 0.0
        let now = stopped
            ? self.clockLayer.timeOffset
            : (parent - self.clockLayer.beginTime) * Double(self.clockLayer.speed) + self.clockLayer.timeOffset
        if stopped != running && abs(now - local) < KaraokeConstants.breakSlack { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if running {
            self.clockLayer.speed = 1.0
            self.clockLayer.timeOffset = 0.0
            self.clockLayer.beginTime = parent - local
        } else {
            self.clockLayer.speed = 0.0
            self.clockLayer.beginTime = 0.0
            self.clockLayer.timeOffset = local
        }
        CATransaction.commit()
    }
}

// MARK: - Main Karaoke Lyrics View

final class KyoKaraokeLyricsView: UIView, UIScrollViewDelegate {
    var onSeek: ((Double) -> Void)?
    var onRetry: (() -> Void)?

    var isPausedForTransition = false {
        didSet {
            if self.isPausedForTransition != oldValue {
                self.updateDisplayLink()
            }
        }
    }

    override var isHidden: Bool {
        didSet {
            self.updateDisplayLink()
            if !self.isHidden && self.window != nil && !self.tops.isEmpty && !self.isPlainMode {
                self.stepClock(at: CACurrentMediaTime())
            }
        }
    }

    private struct LineSpan {
        var startMs: Int
        var endMs: Int
    }

    private struct BreakSpan {
        var startMs: Int
        var endMs: Int
        var lineIndex: Int
    }

    private let scrollView = UIScrollView()
    private let fadeMask = CAGradientLayer()
    private let creditLabel = UILabel()

    // Status overlay (loading / not found / instrumental)
    private let statusContainer = UIView()
    private let statusIconView = UIImageView()
    private let statusDotsContainer = UIView()
    private var loadingDots: [UIView] = []
    private let statusLabel = UILabel()
    private let retryButton = UIButton(type: .system)

    private var displayLink: CADisplayLink?
    private let seekHaptic = UISelectionFeedbackGenerator()
    private var followWorkItem: DispatchWorkItem?

    private var currentTrackKey = ""
    private var status: KyoLyricsStatus = .idle
    private var result: KyoLyricsResult?
    private var lines: [KyoLyricsLine] = []
    private var tops: [CGFloat] = []
    private var shownViews: [Int: KyoKaraokeLineView] = [:]
    private var spans: [LineSpan] = []
    private var breaks: [BreakSpan] = []

    private var style = KaraokeStyle(size: KaraokeConstants.fontSize)
    private var font = UIFont.systemFont(ofSize: KaraokeConstants.fontSize, weight: .bold)
    private var builtWidth: CGFloat = 0.0
    private var buildGeneration: UInt = 0
    private var arrangement: UInt = 0
    private var sightOffset: CGFloat = -.greatestFiniteMagnitude
    private var sightFocus: CGFloat = -.greatestFiniteMagnitude
    private var sightArrangement: UInt = .max

    private var isBrowsing = false
    private var isPlainMode = false
    private var emulateWords = true
    private var focusIndex = -1
    private var focusTop: CGFloat = 0.0
    private var openBreakLine = -1
    private var sungIndices: [Int] = []
    private var breakView: KyoKaraokeBreakView?
    private var breakViewLine = -1

    private var latestPositionMs: Double = 0.0
    private var latestIsPlaying = false
    private var clockMs: Double = 0.0
    private var lastReportedMs: Double = -1.0
    private var lastClockTimestamp: CFTimeInterval = 0.0
    private var stillSince: CFTimeInterval = 0.0
    private var isAppActive = true

    private var strings = KyoLyricsViewStrings(
        searching: "Searching for lyrics…",
        notFound: "Lyrics not available",
        instrumental: "Instrumental",
        retry: "Retry",
        providerCreditFormat: "Lyrics · {0}"
    )

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.backgroundColor = .clear
        self.clipsToBounds = true

        self.fadeMask.colors = [
            UIColor.clear.cgColor,
            UIColor.white.cgColor,
            UIColor.white.cgColor,
            UIColor.clear.cgColor
        ]
        self.fadeMask.locations = [
            0.0,
            NSNumber(value: Double(KaraokeConstants.topEdgeFade)),
            NSNumber(value: Double(1.0 - KaraokeConstants.bottomEdgeFade)),
            1.0
        ]

        self.scrollView.layer.mask = self.fadeMask
        self.scrollView.contentInsetAdjustmentBehavior = .never
        self.scrollView.showsVerticalScrollIndicator = false
        self.scrollView.alwaysBounceVertical = true
        self.scrollView.scrollsToTop = false
        self.scrollView.delegate = self
        self.scrollView.isHidden = true
        self.addSubview(self.scrollView)

        self.creditLabel.font = UIFont.systemFont(ofSize: KaraokeConstants.creditSize, weight: .semibold)
        self.creditLabel.textColor = UIColor.white.withAlphaComponent(KaraokeConstants.creditAlpha)
        self.creditLabel.isHidden = true
        self.addSubview(self.creditLabel)

        self.setupStatusOverlay()

        let tap = UITapGestureRecognizer(target: self, action: #selector(self.handleTap(_:)))
        self.scrollView.addGestureRecognizer(tap)

        NotificationCenter.default.addObserver(self, selector: #selector(self.handleAppActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.handleAppInactive), name: UIApplication.willResignActiveNotification, object: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        self.displayLink?.invalidate()
        self.followWorkItem?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    private func setupStatusOverlay() {
        self.statusContainer.backgroundColor = .clear
        self.addSubview(self.statusContainer)

        self.statusIconView.tintColor = UIColor.white.withAlphaComponent(0.54)
        self.statusIconView.contentMode = .scaleAspectFit
        self.statusContainer.addSubview(self.statusIconView)

        self.statusDotsContainer.backgroundColor = .clear
        self.statusContainer.addSubview(self.statusDotsContainer)
        for _ in 0..<3 {
            let dot = UIView()
            dot.backgroundColor = UIColor.white.withAlphaComponent(0.85)
            dot.layer.cornerRadius = 5.0
            self.statusDotsContainer.addSubview(dot)
            self.loadingDots.append(dot)
        }

        self.statusLabel.font = UIFont.systemFont(ofSize: 17.0, weight: .semibold)
        self.statusLabel.textColor = UIColor.white.withAlphaComponent(0.76)
        self.statusLabel.textAlignment = .center
        self.statusLabel.numberOfLines = 2
        self.statusContainer.addSubview(self.statusLabel)

        self.retryButton.setTitleColor(.white, for: .normal)
        self.retryButton.titleLabel?.font = UIFont.systemFont(ofSize: 14.0, weight: .semibold)
        self.retryButton.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        self.retryButton.layer.cornerRadius = 17.0
        self.retryButton.layer.cornerCurve = .continuous
        self.retryButton.addTarget(self, action: #selector(self.handleRetryTap), for: .touchUpInside)
        self.statusContainer.addSubview(self.retryButton)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if self.window == nil {
            self.followWorkItem?.cancel()
            self.isBrowsing = false
            self.stopLoadingPulse()
        }
        self.updateDisplayLink()
    }

    // MARK: - Public Updates

    func setLyricsState(
        trackKey: String,
        status: KyoLyricsStatus,
        result: KyoLyricsResult?,
        emulateWords: Bool,
        strings: KyoLyricsViewStrings
    ) {
        self.strings = strings
        let trackChanged = trackKey != self.currentTrackKey
        let emulateChanged = emulateWords != self.emulateWords
        self.emulateWords = emulateWords

        if trackChanged {
            self.currentTrackKey = trackKey
            self.clockMs = self.latestPositionMs
            self.lastReportedMs = self.latestPositionMs
            self.lastClockTimestamp = CACurrentMediaTime()
            self.stillSince = 0.0
            self.lines = []
            self.result = nil
            self.builtWidth = 0.0
            self.dropLineViews()
        }

        self.status = status
        let newLines = result?.lines ?? []
        let linesChanged = trackChanged || result != self.result

        if linesChanged {
            self.result = result
            self.lines = newLines
            self.builtWidth = 0.0
            if !newLines.isEmpty {
                self.prepareLineTimings()
                self.updateCredit(provider: result?.provider)
                if self.bounds.width > 0.0 {
                    self.rebuildLayout()
                }
            } else {
                self.dropLineViews()
                self.updateCredit(provider: nil)
            }
        } else if emulateChanged && !self.lines.isEmpty && !self.tops.isEmpty {
            self.restyleForEmulationChange()
        }

        self.updateStatusOverlay()
        self.updateDisplayLink()
    }

    func setEmulateWords(_ emulateWords: Bool) {
        guard emulateWords != self.emulateWords else { return }
        self.emulateWords = emulateWords
        if !self.lines.isEmpty && !self.tops.isEmpty {
            self.restyleForEmulationChange()
        }
    }

    func updatePlayback(positionMs: Double, isPlaying: Bool) {
        let jumped = abs(positionMs - self.latestPositionMs) > 600.0
        self.latestPositionMs = max(0.0, positionMs)
        self.latestIsPlaying = isPlaying
        if jumped {
            self.clockMs = self.latestPositionMs
            self.lastReportedMs = self.latestPositionMs
            self.lastClockTimestamp = CACurrentMediaTime()
        }
        if !self.isHidden && self.window != nil && !self.tops.isEmpty && !self.isPlainMode && !isPlaying {
            self.stepClock(at: CACurrentMediaTime())
        }
    }

    // MARK: - Status Overlay

    private func updateStatusOverlay() {
        let hasLyrics = self.status == .found && !self.lines.isEmpty
        self.scrollView.isHidden = !hasLyrics
        self.creditLabel.isHidden = !hasLyrics || (self.creditLabel.text?.isEmpty ?? true)
        self.statusContainer.isHidden = hasLyrics

        self.retryButton.setTitle(self.strings.retry, for: .normal)
        guard !hasLyrics else {
            self.stopLoadingPulse()
            return
        }

        switch self.status {
        case .idle, .loading:
            self.statusIconView.isHidden = true
            self.statusDotsContainer.isHidden = false
            self.retryButton.isHidden = true
            self.statusLabel.text = self.strings.searching
            self.startLoadingPulse()
        case .instrumental:
            self.stopLoadingPulse()
            self.statusDotsContainer.isHidden = true
            self.statusIconView.isHidden = false
            self.statusIconView.image = UIImage(
                systemName: "music.quarternote.3",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 34.0, weight: .semibold)
            )
            self.retryButton.isHidden = true
            self.statusLabel.text = self.strings.instrumental
        case .notFound, .found:
            self.stopLoadingPulse()
            self.statusDotsContainer.isHidden = true
            self.statusIconView.isHidden = false
            self.statusIconView.image = UIImage(
                systemName: "quote.bubble",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 32.0, weight: .medium)
            )
            self.retryButton.isHidden = false
            self.statusLabel.text = self.strings.notFound
        }
        self.setNeedsLayout()
    }

    private func startLoadingPulse() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        for (idx, dot) in self.loadingDots.enumerated() {
            if dot.layer.animation(forKey: "kyoPulse") != nil { continue }
            let anim = CABasicAnimation(keyPath: "opacity")
            anim.fromValue = 0.25
            anim.toValue = 1.0
            anim.duration = 0.55
            anim.autoreverses = true
            anim.repeatCount = .greatestFiniteMagnitude
            anim.beginTime = CACurrentMediaTime() + Double(idx) * 0.16
            anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            dot.layer.add(anim, forKey: "kyoPulse")
        }
    }

    private func stopLoadingPulse() {
        for dot in self.loadingDots {
            dot.layer.removeAnimation(forKey: "kyoPulse")
        }
    }

    @objc private func handleRetryTap() {
        self.seekHaptic.selectionChanged()
        self.onRetry?()
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        self.scrollView.frame = self.bounds
        self.scrollView.contentSize = self.bounds.size
        self.alignFadeMask()

        self.creditLabel.sizeToFit()
        self.creditLabel.frame = CGRect(
            x: KaraokeConstants.margin,
            y: self.bounds.height - self.creditLabel.bounds.height - 8.0,
            width: min(self.bounds.width - KaraokeConstants.margin * 2.0, self.creditLabel.bounds.width),
            height: self.creditLabel.bounds.height
        )

        self.statusContainer.frame = self.bounds
        let midX = self.bounds.width * 0.5
        let centerY = self.bounds.height * 0.44
        self.statusIconView.frame = CGRect(x: midX - 24.0, y: centerY - 52.0, width: 48.0, height: 42.0)

        let dotsWidth: CGFloat = 3.0 * 10.0 + 2.0 * 10.0
        self.statusDotsContainer.frame = CGRect(x: midX - dotsWidth * 0.5, y: centerY - 34.0, width: dotsWidth, height: 10.0)
        for (idx, dot) in self.loadingDots.enumerated() {
            dot.frame = CGRect(x: CGFloat(idx) * 20.0, y: 0.0, width: 10.0, height: 10.0)
        }

        let labelMaxW = max(120.0, self.bounds.width - 64.0)
        let labelSize = self.statusLabel.sizeThatFits(CGSize(width: labelMaxW, height: 80.0))
        self.statusLabel.frame = CGRect(
            x: (self.bounds.width - labelSize.width) * 0.5,
            y: centerY + 4.0,
            width: labelSize.width,
            height: ceil(labelSize.height)
        )

        let retryTitleSize = (self.strings.retry as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 14.0, weight: .semibold)])
        let retryW = max(108.0, ceil(retryTitleSize.width) + 36.0)
        self.retryButton.frame = CGRect(
            x: (self.bounds.width - retryW) * 0.5,
            y: self.statusLabel.frame.maxY + 18.0,
            width: retryW,
            height: 34.0
        )

        if !self.lines.isEmpty && abs(self.bounds.width - self.builtWidth) > 0.5 {
            self.rebuildLayout()
        }
    }

    private func alignFadeMask() {
        let originY = (self.scrollView.layer.presentation() ?? self.scrollView.layer).bounds.origin.y
        let targetFrame = CGRect(x: 0.0, y: originY, width: self.bounds.width, height: self.bounds.height)
        if targetFrame == self.fadeMask.frame { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.fadeMask.frame = targetFrame
        CATransaction.commit()
    }

    // MARK: - Line Building & Recycling

    private func dropLineViews() {
        for view in self.shownViews.values {
            view.removeFromSuperview()
        }
        self.shownViews.removeAll()
        self.tops = []
        self.sightArrangement = .max
        self.buildGeneration &+= 1
        self.sungIndices.removeAll()
        self.focusIndex = -1
        self.openBreakLine = -1
        self.arrangement &+= 1
        self.breakView?.removeFromSuperview()
        self.breakView = nil
        self.breakViewLine = -1
    }

    private func prepareLineTimings() {
        self.spans = []
        self.breaks = []
        self.isPlainMode = KyoLyricsTimingEngine.finestTiming(in: self.lines) == .none

        var sungTo = 0
        for (idx, line) in self.lines.enumerated() {
            let endMs = line.sungEndMs
            self.spans.append(LineSpan(startMs: line.startMs, endMs: endMs))
            if !self.isPlainMode && line.startMs - sungTo >= KaraokeConstants.breakMinMs {
                self.breaks.append(BreakSpan(startMs: sungTo, endMs: line.startMs, lineIndex: idx))
            }
            sungTo = max(sungTo, endMs)
        }
    }

    private func rebuildLayout() {
        self.dropLineViews()
        self.isBrowsing = false
        self.scrollView.contentOffset = .zero
        self.builtWidth = self.bounds.width
        let contentWidth = self.builtWidth - 2.0 * KaraokeConstants.margin
        guard contentWidth > 40.0 else { return }

        let dynamicSize: CGFloat = self.builtWidth < 360.0 ? 25.0 : KaraokeConstants.fontSize
        self.font = UIFont.systemFont(ofSize: dynamicSize, weight: .bold)
        self.style = KaraokeStyle(size: dynamicSize)

        let linesSnapshot = self.lines
        let styleSnapshot = self.style
        let generation = self.buildGeneration
        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            let computedTops = KaraokeLayoutEngine.computeTops(
                lines: linesSnapshot,
                width: contentWidth,
                style: styleSnapshot,
                gap: KaraokeConstants.lineGap
            )
            DispatchQueue.main.async {
                guard let self, self.buildGeneration == generation else { return }
                self.tops = computedTops
                self.placeLines(animated: false)
                self.showLinesInSight()
                if !self.isPlainMode {
                    self.stepClock(at: CACurrentMediaTime())
                }
            }
        }
    }

    private func restyleForEmulationChange() {
        let fade = CATransition()
        fade.type = .fade
        fade.duration = KaraokeConstants.restyleFade
        self.scrollView.layer.add(fade, forKey: "kyoRestyle")

        for view in self.shownViews.values {
            view.removeFromSuperview()
        }
        self.shownViews.removeAll()
        self.sightArrangement = .max
        self.placeLines(animated: false)
        self.showLinesInSight()
        for idx in self.sungIndices {
            self.viewForLine(at: idx)?.isActive = true
        }
        for view in self.shownViews.values {
            view.layer.removeAnimation(forKey: "kyoLineBlur")
            if self.sungIndices.contains(where: { self.shownViews[$0] === view }) {
                view.showTime(self.clockMs)
            }
        }
    }

    private func updateCredit(provider: String?) {
        if let provider, !provider.isEmpty {
            let formatted = self.strings.providerCreditFormat.replacingOccurrences(of: "{0}", with: provider)
            self.creditLabel.text = formatted
        } else {
            self.creditLabel.text = nil
        }
        self.creditLabel.isHidden = self.scrollView.isHidden || (self.creditLabel.text?.isEmpty ?? true)
        self.setNeedsLayout()
    }

    private func breakRoomHeight() -> CGFloat {
        return ceil(self.font.lineHeight) + KaraokeConstants.lineGap
    }

    private func topOfLine(_ index: Int) -> CGFloat {
        guard index >= 0 && index < self.tops.count else { return 0.0 }
        let baseTop = self.bounds.height * KaraokeConstants.anchorFraction + self.tops[index] - self.focusTop
        return (self.openBreakLine >= 0 && index >= self.openBreakLine) ? (baseTop + self.breakRoomHeight()) : baseTop
    }

    private func distanceOf(_ index: Int) -> Int {
        if self.isPlainMode { return 0 }
        if self.openBreakLine >= 0 {
            return index >= self.openBreakLine ? (index - self.openBreakLine + 1) : (self.openBreakLine - index)
        }
        if self.sungIndices.isEmpty {
            return abs(index - max(0, self.focusIndex))
        }
        var nearest = Int.max
        for sung in self.sungIndices {
            nearest = min(nearest, abs(index - sung))
        }
        return nearest
    }

    private func viewForLine(at index: Int) -> KyoKaraokeLineView? {
        if let existing = self.shownViews[index] { return existing }
        guard index >= 0 && index < self.lines.count && index < self.tops.count else { return nil }
        let width = self.builtWidth - 2.0 * KaraokeConstants.margin
        guard width > 0.0 else { return nil }
        let view = KyoKaraokeLineView(
            line: self.lines[index],
            width: width,
            style: self.style,
            blurred: !self.isPlainMode,
            emulateWords: self.emulateWords
        )
        if self.isPlainMode {
            view.showPlain()
        }
        self.scrollView.addSubview(view)
        self.shownViews[index] = view
        self.placeLineView(view, at: index, animated: false)
        return view
    }

    private func showLinesInSight() {
        guard !self.tops.isEmpty else { return }
        let offset = (self.scrollView.layer.presentation() ?? self.scrollView.layer).bounds.origin.y
        if offset == self.sightOffset && self.focusTop == self.sightFocus && self.arrangement == self.sightArrangement {
            return
        }
        self.sightOffset = offset
        self.sightFocus = self.focusTop
        self.sightArrangement = self.arrangement

        let height = self.bounds.height
        let fromY = offset - KaraokeConstants.sightBehind * height
        let toY = offset + (1.0 + KaraokeConstants.sightAhead) * height
        let slack = KaraokeConstants.sightSlack * height

        var gone: [Int] = []
        for (idx, view) in self.shownViews {
            let top = self.topOfLine(idx)
            let bottom = top + view.bounds.height
            if !self.sungIndices.contains(idx) && (bottom < fromY - slack || top > toY + slack) {
                gone.append(idx)
            }
        }
        for idx in gone {
            self.shownViews[idx]?.removeFromSuperview()
            self.shownViews.removeValue(forKey: idx)
        }

        let count = self.tops.count
        var wanted: [Int] = []
        for idx in 0..<count {
            if self.shownViews[idx] != nil { continue }
            let top = self.topOfLine(idx)
            let bottom = idx + 1 < count ? (self.topOfLine(idx + 1) - KaraokeConstants.lineGap) : (top + height)
            if bottom < fromY || top > toY { continue }
            wanted.append(idx)
        }

        let midY = offset + height * 0.5
        wanted.sort { abs(self.topOfLine($0) - midY) < abs(self.topOfLine($1) - midY) }

        var created = 0
        for idx in wanted {
            if created >= KaraokeConstants.linesPerFrame {
                self.sightOffset = -.greatestFiniteMagnitude
                break
            }
            _ = self.viewForLine(at: idx)
            created += 1
        }
    }

    private func placeLineView(_ view: KyoKaraokeLineView, at index: Int, animated: Bool) {
        let height = self.bounds.height
        let distance = self.distanceOf(index)
        let below = index - self.focusIndex
        let frame = CGRect(
            x: KaraokeConstants.margin,
            y: self.topOfLine(index),
            width: view.bounds.width,
            height: view.bounds.height
        )
        let center = CGPoint(x: view.alignsRight ? frame.maxX : KaraokeConstants.margin, y: frame.midY)
        let scale: CGFloat = distance == 0 ? 1.0 : KaraokeConstants.dimScale
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        view.blurRadius = (distance == 0 || self.isBrowsing)
            ? 0.0
            : min(KaraokeConstants.maxBlur, CGFloat(distance) * KaraokeConstants.blurPerLine)

        let expandedBounds = self.bounds.insetBy(dx: 0.0, dy: -height * 0.5)
        let isNear = expandedBounds.intersects(frame) || expandedBounds.intersects(view.frame)
        if !animated || !isNear || UIAccessibility.isReduceMotionEnabled {
            view.center = center
            view.transform = transform
            return
        }
        let delay: TimeInterval = below > 0 ? min(0.28, Double(below) * 0.038) : 0.0
        UIView.animate(
            withDuration: 0.68,
            delay: delay,
            usingSpringWithDamping: 0.86,
            initialSpringVelocity: 0.0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            view.center = center
            view.transform = transform
        }
    }

    private func placeLines(animated: Bool) {
        guard !self.isBrowsing, !self.tops.isEmpty else { return }
        let clampedFocus = max(0, min(self.tops.count - 1, self.focusIndex))
        self.focusTop = self.isPlainMode ? 0.0 : self.tops[clampedFocus]
        self.showLinesInSight()
        for (idx, view) in self.shownViews {
            self.placeLineView(view, at: idx, animated: animated)
        }
        self.placeBreakView()

        let lastTop = (self.tops.last ?? 0.0) + (self.openBreakLine >= 0 ? self.breakRoomHeight() : 0.0)
        let topInset = self.isPlainMode ? 0.0 : self.focusTop
        let bottomInset = max(0.0, lastTop - self.focusTop + 80.0)
        self.scrollView.contentInset = UIEdgeInsets(top: topInset, left: 0.0, bottom: bottomInset, right: 0.0)
    }

    private func placeBreakView() {
        guard self.openBreakLine >= 0, self.openBreakLine < self.lines.count else {
            self.breakView?.removeFromSuperview()
            return
        }
        if self.breakView == nil {
            self.breakView = KyoKaraokeBreakView(font: self.font)
            self.breakViewLine = -1
        }
        guard let dots = self.breakView else { return }
        if self.breakViewLine != self.openBreakLine {
            dots.rightToLeft = KyoLyricsTimingEngine.readsRightToLeft(self.lines[self.openBreakLine].plainText)
            if let pause = self.breaks.first(where: { $0.lineIndex == self.openBreakLine }) {
                dots.play(from: pause.startMs, to: pause.endMs)
            }
            self.breakViewLine = self.openBreakLine
        }
        if dots.superview !== self.scrollView {
            self.scrollView.addSubview(dots)
        }
        dots.alignsRight = KyoLyricsTimingEngine.alignsRight(self.lines[self.openBreakLine])
        let top = self.topOfLine(self.openBreakLine) - self.breakRoomHeight()
        dots.frame = CGRect(
            x: KaraokeConstants.margin,
            y: top,
            width: self.builtWidth - 2.0 * KaraokeConstants.margin,
            height: dots.bounds.height
        )
    }

    // MARK: - Playback Sync & DisplayLink

    private func updateDisplayLink() {
        let shouldRun = self.window != nil
            && !self.isHidden
            && !self.isPausedForTransition
            && self.isAppActive
            && self.status == .found
            && !self.lines.isEmpty
            && !self.isPlainMode
        if shouldRun {
            if self.displayLink == nil {
                let proxy = KyoKaraokeDisplayLinkProxy(target: self)
                let link = CADisplayLink(target: proxy, selector: #selector(KyoKaraokeDisplayLinkProxy.tick))
                if #available(iOS 15.0, *) {
                    link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
                }
                link.add(to: .main, forMode: .common)
                self.displayLink = link
            }
            self.displayLink?.isPaused = false
        } else {
            self.displayLink?.invalidate()
            self.displayLink = nil
        }
    }

    fileprivate func handleTick() {
        guard !self.tops.isEmpty else { return }
        self.alignFadeMask()
        if self.isPlainMode {
            self.showLinesInSight()
            return
        }
        let targetTimestamp = self.displayLink?.targetTimestamp ?? CACurrentMediaTime()
        self.stepClock(at: targetTimestamp)
    }

    private func stepClock(at shownTimestamp: CFTimeInterval) {
        let running = self.latestIsPlaying
        if running {
            self.stillSince = 0.0
        } else if self.stillSince == 0.0 {
            self.stillSince = shownTimestamp
        }

        let raw = self.latestPositionMs
        let nowMedia = CACurrentMediaTime()
        let reported = raw + ((running && raw != self.lastReportedMs) ? (shownTimestamp - nowMedia) * 1000.0 : 0.0)
        let predicted = self.clockMs + ((running && self.lastClockTimestamp > 0.0) ? (shownTimestamp - self.lastClockTimestamp) * 1000.0 : 0.0)

        if raw != self.lastReportedMs || !running || abs(raw - predicted) > KaraokeConstants.clockSnapMs {
            let target = (raw != self.lastReportedMs) ? reported : raw
            let err = target - predicted
            if raw < 0.0 || !running || abs(err) > KaraokeConstants.clockSnapMs {
                self.clockMs = target
            } else {
                self.clockMs = predicted + err * KaraokeConstants.clockPull
            }
        } else {
            self.clockMs = predicted
        }
        self.lastReportedMs = raw
        self.lastClockTimestamp = shownTimestamp

        let (activeSung, newFocus, newBreak) = self.computeSungState(at: self.clockMs)
        if newFocus != self.focusIndex || newBreak != self.openBreakLine || activeSung != self.sungIndices {
            for oldIdx in self.sungIndices where !activeSung.contains(oldIdx) {
                self.shownViews[oldIdx]?.isActive = false
            }
            for newIdx in activeSung where !self.sungIndices.contains(newIdx) {
                self.viewForLine(at: newIdx)?.isActive = true
            }
            let jumped = abs(newFocus - self.focusIndex) > 2
            self.sungIndices = activeSung
            self.focusIndex = newFocus
            self.openBreakLine = newBreak
            self.arrangement &+= 1
            if newBreak < 0 {
                self.breakView?.removeFromSuperview()
            }
            self.placeLines(animated: !jumped)
        } else {
            self.showLinesInSight()
        }

        for idx in self.sungIndices {
            self.shownViews[idx]?.showTime(self.clockMs)
        }
        if let dots = self.breakView, dots.superview != nil {
            let breakRunning = running && (self.stillSince == 0.0 || shownTimestamp - self.stillSince < KaraokeConstants.stillFor)
            dots.showTime(self.clockMs, running: breakRunning, at: shownTimestamp)
        }
    }

    private func computeSungState(at nowMs: Double) -> ([Int], Int, Int) {
        let count = self.lines.count
        var last = -1
        while last + 1 < count && Double(self.spans[last + 1].startMs) <= nowMs {
            last += 1
        }
        var openBreak = -1
        var breakLine = -1
        for pause in self.breaks {
            if nowMs < Double(pause.startMs) || nowMs >= Double(pause.endMs) { continue }
            breakLine = pause.lineIndex
            if nowMs < Double(pause.endMs) - KaraokeConstants.breakCollapse * 1000.0 {
                openBreak = pause.lineIndex
            }
        }
        var found: [Int] = []
        if last >= 0 {
            for idx in 0...last {
                if found.count >= KaraokeConstants.mostSung { break }
                if Double(self.spans[idx].endMs) > nowMs || (idx == last && breakLine < 0) {
                    found.append(idx)
                }
            }
        }
        let focus = breakLine >= 0 ? breakLine : (found.first ?? last)
        return (found, focus, openBreak)
    }

    // MARK: - Interaction (Tap to Seek & Manual Scroll)

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard !self.isPlainMode, self.status == .found else { return }
        let point = recognizer.location(in: self.scrollView)
        for view in self.shownViews.values {
            let hitRect = view.frame.insetBy(dx: -KaraokeConstants.margin, dy: -KaraokeConstants.lineGap * 0.5)
            guard hitRect.contains(point) else { continue }
            let targetSec = Double(view.line.startMs) / 1000.0
            self.clockMs = Double(view.line.startMs)
            self.lastReportedMs = Double(view.line.startMs)
            self.latestPositionMs = Double(view.line.startMs)
            self.seekHaptic.selectionChanged()
            self.onSeek?(targetSec)
            self.resumeFollowingSong()
            return
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        self.followWorkItem?.cancel()
        self.isBrowsing = true
        for view in self.shownViews.values {
            view.blurRadius = 0.0
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        self.alignFadeMask()
        self.showLinesInSight()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate && !self.isPlainMode {
            self.scheduleFollowReturn()
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        if !self.isPlainMode {
            self.scheduleFollowReturn()
        }
    }

    private func scheduleFollowReturn() {
        self.followWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.resumeFollowingSong()
        }
        self.followWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + KaraokeConstants.browseHoldSeconds, execute: item)
    }

    private func resumeFollowingSong() {
        self.followWorkItem?.cancel()
        guard self.isBrowsing else { return }
        self.isBrowsing = false
        if UIAccessibility.isReduceMotionEnabled {
            self.scrollView.contentOffset = .zero
        } else {
            UIView.animate(
                withDuration: 0.65,
                delay: 0.0,
                usingSpringWithDamping: 0.9,
                initialSpringVelocity: 0.0,
                options: [.allowUserInteraction]
            ) {
                self.scrollView.contentOffset = .zero
            }
        }
        self.placeLines(animated: true)
    }

    @objc private func handleAppActive() {
        self.isAppActive = true
        self.updateDisplayLink()
    }

    @objc private func handleAppInactive() {
        self.isAppActive = false
        self.updateDisplayLink()
    }
}
