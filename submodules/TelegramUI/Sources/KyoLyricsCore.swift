import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

// KYOGRAM: Apple Music-style synced lyrics models, parsers (TTML, LRC, Enhanced LRC, YRC, Richsync),
// title normalization, and word-emulation timing engine.

public enum KyoLyricsTiming: Int, Codable, Equatable, Comparable, Sendable {
    case words = 0 // real per-word or per-syllable timestamps from the source
    case line = 1  // line-level timestamps; words have proportional estimates for optional sweep
    case none = 2  // plain untimed lyrics

    public static func < (lhs: Self, rhs: Self) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

public enum KyoLyricsAlign: Int, Codable, Equatable, Sendable {
    case leading = 0
    case trailing = 1
}

public enum KyoLyricsStatus: Int, Equatable, Sendable {
    case idle = 0
    case loading = 1
    case found = 2
    case notFound = 3
    case instrumental = 4
}

public enum KyoLyricsLineDisplayMode: Equatable, Sendable {
    case realWordSweep
    case emulatedWordSweep
    case wholeLineHighlight
    case plain
}

public struct KyoLyricsWord: Codable, Equatable, Sendable {
    public var text: String
    public var startMs: Int
    public var endMs: Int
    public var joined: Bool

    public init(text: String, startMs: Int = 0, endMs: Int = 0, joined: Bool = false) {
        self.text = text
        self.startMs = startMs
        self.endMs = endMs
        self.joined = joined
    }
}

public final class KyoLyricsLine: Codable, Equatable {
    public var words: [KyoLyricsWord]
    public var startMs: Int
    public var endMs: Int
    public var voice: String?
    public var align: KyoLyricsAlign
    public var timing: KyoLyricsTiming
    public var backing: KyoLyricsLine?
    public var pronunciation: KyoLyricsLine?
    public var translation: String?

    public init(
        words: [KyoLyricsWord],
        startMs: Int = 0,
        endMs: Int = 0,
        voice: String? = nil,
        align: KyoLyricsAlign = .leading,
        timing: KyoLyricsTiming = .words,
        backing: KyoLyricsLine? = nil,
        pronunciation: KyoLyricsLine? = nil,
        translation: String? = nil
    ) {
        self.words = words
        self.startMs = startMs
        self.endMs = endMs
        self.voice = voice
        self.align = align
        self.timing = timing
        self.backing = backing
        self.pronunciation = pronunciation
        self.translation = translation
    }

    public var plainText: String {
        var result = ""
        for word in self.words {
            if !result.isEmpty && !word.joined {
                result.append(" ")
            }
            result.append(word.text)
        }
        return result
    }

    public var sungEndMs: Int {
        if let backing = self.backing {
            return max(self.endMs, backing.endMs)
        }
        return self.endMs
    }

    public static func == (lhs: KyoLyricsLine, rhs: KyoLyricsLine) -> Bool {
        return lhs.words == rhs.words
            && lhs.startMs == rhs.startMs
            && lhs.endMs == rhs.endMs
            && lhs.voice == rhs.voice
            && lhs.align == rhs.align
            && lhs.timing == rhs.timing
            && lhs.backing == rhs.backing
            && lhs.pronunciation == rhs.pronunciation
            && lhs.translation == rhs.translation
    }
}

public struct KyoLyricsResult: Codable, Equatable {
    public var provider: String?
    public var synced: Bool
    public var wordTimed: Bool
    public var lines: [KyoLyricsLine]
    public var title: String?
    public var artist: String?
    public var album: String?
    public var durationSeconds: Int
    public var instrumental: Bool

    public init(
        provider: String? = nil,
        synced: Bool = false,
        wordTimed: Bool = false,
        lines: [KyoLyricsLine] = [],
        title: String? = nil,
        artist: String? = nil,
        album: String? = nil,
        durationSeconds: Int = 0,
        instrumental: Bool = false
    ) {
        self.provider = provider
        self.synced = synced
        self.wordTimed = wordTimed
        self.lines = lines
        self.title = title
        self.artist = artist
        self.album = album
        self.durationSeconds = durationSeconds
        self.instrumental = instrumental
    }
}

public struct KyoLyricsQuery: Equatable, Hashable, Sendable {
    public var trackKey: String
    public var title: String
    public var artist: String
    public var album: String?
    public var durationSeconds: Int

    public init(trackKey: String, title: String, artist: String, album: String? = nil, durationSeconds: Int = 0) {
        self.trackKey = trackKey
        self.title = title
        self.artist = artist
        self.album = album
        self.durationSeconds = durationSeconds
    }
}

// MARK: - Timing & Word-Emulation Engine

public enum KyoLyricsTimingEngine {
    private static let lineBaseMs = 350
    private static let msPerLetter = 75
    private static let minGapShare = 0.6
    private static let maxStretch = 1.8
    private static let wordWeight = 2
    private static let syllableLetters = 3

    private static let unspacedCharacterSet: CharacterSet = {
        var set = CharacterSet()
        set.insert(charactersIn: UnicodeScalar(0x3000)!...UnicodeScalar(0x303F)!) // CJK punctuation
        set.insert(charactersIn: UnicodeScalar(0x3040)!...UnicodeScalar(0x30FF)!) // Hiragana & Katakana
        set.insert(charactersIn: UnicodeScalar(0x3400)!...UnicodeScalar(0x4DBF)!) // CJK Extension A
        set.insert(charactersIn: UnicodeScalar(0x4E00)!...UnicodeScalar(0x9FFF)!) // CJK Unified Ideographs
        set.insert(charactersIn: UnicodeScalar(0xAC00)!...UnicodeScalar(0xD7A3)!) // Hangul Syllables
        set.insert(charactersIn: UnicodeScalar(0xF900)!...UnicodeScalar(0xFAFF)!) // Compatibility Ideographs
        set.insert(charactersIn: UnicodeScalar(0xFF66)!...UnicodeScalar(0xFF9D)!) // Halfwidth Katakana
        return set
    }()

    private static let rtlLetterSet: CharacterSet = {
        var scripts = CharacterSet()
        scripts.insert(charactersIn: UnicodeScalar(0x0590)!...UnicodeScalar(0x08FF)!)
        scripts.insert(charactersIn: UnicodeScalar(0xFB1D)!...UnicodeScalar(0xFDFF)!)
        scripts.insert(charactersIn: UnicodeScalar(0xFE70)!...UnicodeScalar(0xFEFF)!)
        scripts.insert(charactersIn: UnicodeScalar(0x10800)!...UnicodeScalar(0x10FFF)!)
        scripts.insert(charactersIn: UnicodeScalar(0x1E800)!...UnicodeScalar(0x1EFFF)!)
        return scripts.intersection(.letters)
    }()

    private static let ltrLetterSet: CharacterSet = {
        return CharacterSet.letters.subtracting(rtlLetterSet)
    }()

    /// Strict timing display rule:
    /// - Real word/syllable-synced lines ALWAYS sweep with real timestamps (never emulated, even if toggle is off).
    /// - Line-synced lines sweep with proportional word emulation when `emulateWords` is on, or highlight whole-line when off.
    /// - Plain untimed lines render statically.
    public static func displayMode(for timing: KyoLyricsTiming, emulateWords: Bool) -> KyoLyricsLineDisplayMode {
        switch timing {
        case .words:
            return .realWordSweep
        case .line:
            return emulateWords ? .emulatedWordSweep : .wholeLineHighlight
        case .none:
            return .plain
        }
    }

    public static func shouldSweepWords(for timing: KyoLyricsTiming, emulateWords: Bool) -> Bool {
        switch self.displayMode(for: timing, emulateWords: emulateWords) {
        case .realWordSweep, .emulatedWordSweep:
            return true
        case .wholeLineHighlight, .plain:
            return false
        }
    }

    public static func isUnspacedScript(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        return text.unicodeScalars.contains { self.unspacedCharacterSet.contains($0) }
    }

    public static func readsRightToLeft(_ text: String) -> Bool {
        guard let firstRTL = text.rangeOfCharacter(from: self.rtlLetterSet)?.lowerBound else {
            return false
        }
        guard let firstLTR = text.rangeOfCharacter(from: self.ltrLetterSet)?.lowerBound else {
            return true
        }
        return firstRTL < firstLTR
    }

    public static func alignsRight(_ line: KyoLyricsLine) -> Bool {
        return (line.align == .trailing) != self.readsRightToLeft(line.plainText)
    }

    public static func finestTiming(in lines: [KyoLyricsLine]) -> KyoLyricsTiming {
        var finest: KyoLyricsTiming = .none
        for line in lines {
            if line.timing < finest {
                finest = line.timing
            }
        }
        return finest
    }

    public static func leadLineIndex(in lines: [KyoLyricsLine], atMs ms: Int) -> Int {
        var last = -1
        while last + 1 < lines.count && lines[last + 1].startMs <= ms {
            last += 1
        }
        if last > 0 {
            for index in 0..<last {
                if lines[index].sungEndMs > ms {
                    return index
                }
            }
        }
        return last
    }

    public static func alignVoices(_ lines: [KyoLyricsLine]) {
        var heard: [String] = []
        for line in lines {
            guard let voice = line.voice, !voice.isEmpty, !heard.contains(voice) else { continue }
            heard.append(voice)
        }
        guard heard.count >= 2 else { return }
        let trailingVoice = heard[1]
        for line in lines {
            let align: KyoLyricsAlign = (line.voice == trailingVoice) ? .trailing : .leading
            line.align = align
            line.backing?.align = align
        }
    }

    public static func letterCount(in text: String) -> Int {
        var count = 0
        let alnum = CharacterSet.alphanumerics
        for character in text {
            guard let scalar = character.unicodeScalars.first else { continue }
            if self.unspacedCharacterSet.contains(scalar) {
                count += self.syllableLetters
            } else if alnum.contains(scalar) {
                count += 1
            }
        }
        return count
    }

    public static func pieces(of lineText: String) -> [KyoLyricsWord] {
        var pieces: [KyoLyricsWord] = []
        let tokens = lineText.components(separatedBy: .whitespacesAndNewlines)
        for token in tokens where !token.isEmpty {
            let firstIndex = pieces.count
            if !self.isUnspacedScript(token) {
                pieces.append(KyoLyricsWord(text: token))
            } else {
                var run = ""
                for character in token {
                    guard let scalar = character.unicodeScalars.first else { continue }
                    if !self.unspacedCharacterSet.contains(scalar) {
                        run.append(character)
                    } else {
                        if !run.isEmpty {
                            pieces.append(KyoLyricsWord(text: run))
                            run = ""
                        }
                        pieces.append(KyoLyricsWord(text: String(character)))
                    }
                }
                if !run.isEmpty {
                    pieces.append(KyoLyricsWord(text: run))
                }
            }
            if firstIndex + 1 < pieces.count {
                for idx in (firstIndex + 1)..<pieces.count {
                    pieces[idx].joined = true
                }
            }
        }
        return pieces
    }

    private static func isBreakLine(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "♪" || trimmed == "♫"
    }

    public static func estimatedLine(text: String, startMs: Int, gapMs: Int) -> KyoLyricsLine? {
        var words = self.pieces(of: text)
        guard !words.isEmpty else { return nil }
        var totalWeight = 0
        var totalLetters = 0
        let counts = words.map { self.letterCount(in: $0.text) }
        for count in counts {
            totalLetters += count
            totalWeight += count + self.wordWeight
        }
        let estimate = self.lineBaseMs + totalLetters * self.msPerLetter
        var sung = estimate
        if gapMs > 0 {
            sung = max(Int(Double(gapMs) * self.minGapShare), estimate)
            sung = min(sung, Int(Double(estimate) * self.maxStretch))
            sung = min(sung, gapMs)
        }
        sung = max(sung, 100)

        var cursor = Double(startMs)
        for index in words.indices {
            words[index].startMs = Int(cursor)
            if totalWeight > 0 {
                cursor += Double(sung) * Double(counts[index] + self.wordWeight) / Double(totalWeight)
            }
            words[index].endMs = max(words[index].startMs, Int(cursor))
        }
        return KyoLyricsLine(
            words: words,
            startMs: startMs,
            endMs: startMs + sung,
            timing: .line
        )
    }

    public static func estimatedLines(starts: [Int], texts: [String]) -> [KyoLyricsLine]? {
        guard starts.count == texts.count else { return nil }
        var lines: [KyoLyricsLine] = []
        for index in texts.indices {
            if self.isBreakLine(texts[index]) {
                continue
            }
            let start = starts[index]
            let gap = index + 1 < starts.count ? max(0, starts[index + 1] - start) : 0
            if let line = self.estimatedLine(text: texts[index], startMs: start, gapMs: gap) {
                lines.append(line)
            }
        }
        return lines.isEmpty ? nil : lines
    }

    public static func staticLines(texts: [String]) -> [KyoLyricsLine]? {
        var lines: [KyoLyricsLine] = []
        for text in texts {
            if self.isBreakLine(text) { continue }
            let words = self.pieces(of: text)
            guard !words.isEmpty else { continue }
            lines.append(KyoLyricsLine(words: words, timing: .none))
        }
        return lines.isEmpty ? nil : lines
    }
}

// MARK: - Title & Artist Normalization

public enum KyoLyricsTitleNormalizer {
    private static let fileExtensionRegex = try? NSRegularExpression(
        pattern: #"\.(?:mp3|m4a|flac|wav|ogg|opus|aac|alac|wma)$"#,
        options: [.caseInsensitive]
    )

    private static let noiseTagsRegex = try? NSRegularExpression(
        pattern: #"\s*[\(\[](?:official\s*(?:audio|video|music\s*video|lyric\s*video|visualizer)|lyrics?|audio|visualizer|hd|hq|explicit|clean|radio\s*edit|original\s*mix|free\s*(?:dl|download)|(?:20\d\d|19\d\d)?\s*remaster(?:ed)?(?:\s*\d{4})?|deluxe(?:\s*edition)?|bonus\s*track|prod\.?[^\)\]]*)[\)\]]"#,
        options: [.caseInsensitive]
    )

    private static let featAndBracketsRegex = try? NSRegularExpression(
        pattern: #"\s*(?:\((?:feat|ft|featuring|with)\.?[^\)]*\)|\[[^\]]*\]|\s+(?:feat|ft|featuring)\.?\s+.*|\s+\+\s+.*)"#,
        options: [.caseInsensitive]
    )

    private static let trailingRemasterRegex = try? NSRegularExpression(
        pattern: #"\s*[-–—]\s*(?:\d{4}\s*)?remaster(?:ed)?(?:\s*\d{4})?$"#,
        options: [.caseInsensitive]
    )

    public static func stripNoiseTags(_ rawTitle: String) -> String {
        guard !rawTitle.isEmpty else { return "" }
        var cleaned = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if let regex = self.fileExtensionRegex {
            cleaned = regex.stringByReplacingMatches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned), withTemplate: "")
        }
        if let regex = self.noiseTagsRegex {
            cleaned = regex.stringByReplacingMatches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned), withTemplate: "")
        }
        if let regex = self.trailingRemasterRegex {
            cleaned = regex.stringByReplacingMatches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned), withTemplate: "")
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func stripFeatAndBrackets(_ title: String) -> String {
        guard !title.isEmpty else { return "" }
        let cleaned: String
        if let regex = self.featAndBracketsRegex {
            cleaned = regex.stringByReplacingMatches(in: title, range: NSRange(title.startIndex..., in: title), withTemplate: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return cleaned.isEmpty ? title : cleaned
    }

    public static func leadArtist(_ artist: String) -> String {
        let trimmed = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let separators = [", ", " & ", " x ", " X ", " + ", " feat.", " ft.", " featuring ", " vs. ", " vs "]
        var lead = trimmed
        for sep in separators {
            if let range = lead.range(of: sep, options: .caseInsensitive), range.lowerBound > lead.startIndex {
                lead = String(lead[..<range.lowerBound])
            }
        }
        let result = lead.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? trimmed : result
    }

    public static func candidateQueries(for raw: KyoLyricsQuery) -> [KyoLyricsQuery] {
        var output: [KyoLyricsQuery] = []
        let rawTitle = raw.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawArtist = raw.artist.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTitle = self.stripNoiseTags(rawTitle)

        func appendUnique(title: String, artist: String) {
            let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let a = artist.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            let candidate = KyoLyricsQuery(
                trackKey: raw.trackKey,
                title: t,
                artist: a,
                album: raw.album,
                durationSeconds: raw.durationSeconds
            )
            if !output.contains(where: {
                $0.title.caseInsensitiveCompare(candidate.title) == .orderedSame
                && $0.artist.caseInsensitiveCompare(candidate.artist) == .orderedSame
            }) {
                output.append(candidate)
            }
        }

        // Detect "Artist - Track" embedded inside the title field.
        var splitArtist: String?
        var splitTitle: String?
        for sep in [" - ", " – ", " — "] {
            if let range = cleanTitle.range(of: sep),
               range.lowerBound > cleanTitle.startIndex,
               range.upperBound < cleanTitle.endIndex {
                let left = String(cleanTitle[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let right = String(cleanTitle[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                let lowerLeft = left.lowercased()
                let looksLikePart = lowerLeft.hasPrefix("part ") || lowerLeft.hasPrefix("pt ") || lowerLeft.hasPrefix("pt.")
                    || lowerLeft.hasPrefix("act ") || lowerLeft.hasPrefix("disc ") || lowerLeft.hasPrefix("vol ")
                    || lowerLeft.hasPrefix("chapter ")
                if !left.isEmpty && left.count <= 48 && !right.isEmpty && !looksLikePart {
                    splitArtist = left
                    splitTitle = right
                    break
                }
            }
        }

        if let splitArtist, let splitTitle {
            appendUnique(title: splitTitle, artist: splitArtist)
            if !rawArtist.isEmpty && rawArtist.lowercased().contains(splitArtist.lowercased()) {
                appendUnique(title: splitTitle, artist: rawArtist)
            }
            let bareSplitTitle = self.stripFeatAndBrackets(splitTitle)
            if bareSplitTitle != splitTitle {
                appendUnique(title: bareSplitTitle, artist: self.leadArtist(splitArtist))
            }
            if !rawArtist.isEmpty {
                appendUnique(title: cleanTitle, artist: rawArtist)
            }
        } else {
            if !rawArtist.isEmpty {
                appendUnique(title: cleanTitle, artist: rawArtist)
                let bareTitle = self.stripFeatAndBrackets(cleanTitle)
                let firstArtist = self.leadArtist(rawArtist)
                if bareTitle != cleanTitle || firstArtist != rawArtist {
                    appendUnique(title: bareTitle, artist: firstArtist)
                }
                if cleanTitle != rawTitle {
                    appendUnique(title: rawTitle, artist: rawArtist)
                }
            } else if !cleanTitle.isEmpty {
                appendUnique(title: cleanTitle, artist: "")
            }
        }

        if output.isEmpty && !rawTitle.isEmpty {
            output.append(raw)
        }
        return Array(output.prefix(3))
    }
}

// MARK: - TTML Parser

public enum KyoTTMLParser {
    public static func parseClockMs(_ clock: String?) -> Int {
        guard var text = clock?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return -1
        }
        var scale = 1000.0
        if text.hasSuffix("ms") {
            scale = 1.0
            text = String(text.dropLast(2))
        } else if text.hasSuffix("s") {
            text = String(text.dropLast(1))
        }
        let parts = text.components(separatedBy: ":")
        guard parts.count <= 3 else { return -1 }
        let allowed = CharacterSet(charactersIn: "0123456789.")
        var total = 0.0
        for part in parts {
            guard !part.isEmpty,
                  part.rangeOfCharacter(from: allowed.inverted) == nil,
                  let value = Double(part) else {
                return -1
            }
            total = total * 60.0 + value
        }
        let multiplier = parts.count > 1 ? 1000.0 : scale
        return Int((total * multiplier).rounded())
    }

    public static func parseLines(_ xml: String, preferredTranslationLanguage: String? = nil) -> [KyoLyricsLine]? {
        guard !xml.isEmpty, let data = xml.data(using: .utf8) else { return nil }
        let reader = TTMLReader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.shouldProcessNamespaces = false
        _ = parser.parse()
        guard !reader.lines.isEmpty else { return nil }
        KyoLyricsTimingEngine.alignVoices(reader.lines)
        reader.applyHeadMetadata(preferredTranslationLanguage: preferredTranslationLanguage)
        return reader.lines
    }

    private final class WordContainer {
        var words: [KyoLyricsWord] = []
        var spaced = true
    }

    private struct HeadText {
        var words: [KyoLyricsWord]
        var backingWords: [KyoLyricsWord]
        var plain: String
    }

    private enum HeadPart {
        case none
        case translation
        case pronunciation
    }

    private final class TTMLReader: NSObject, XMLParserDelegate {
        var lines: [KyoLyricsLine] = []
        private var keys: [String?] = []
        private var translationLanguages: [String] = []
        private var pronunciationLanguages: [String] = []
        private var translations: [String: [String: HeadText]] = [:]
        private var pronunciations: [String: [String: HeadText]] = [:]

        private var stack: [WordContainer] = []
        private var backing: WordContainer?
        private var lineStartMs = -1
        private var lineEndMs = -1
        private var voice: String?
        private var key: String?
        private var part: HeadPart = .none
        private var reading: HeadPart = .none
        private var language = ""
        private var plain = ""
        private var backingPlain = ""
        private var currentWord: String?
        private var wordStartMs = 0
        private var wordEndMs = 0
        private var spanDepth = 0
        private var bgDepth = 0
        private var wordDepth = 0
        private var byModel = false

        private var topContainer: WordContainer? {
            return self.stack.last
        }

        private func openLine() {
            self.stack = [WordContainer()]
            self.backing = nil
            self.currentWord = nil
            self.spanDepth = 0
            self.bgDepth = 0
            self.wordDepth = 0
            self.plain = ""
            self.backingPlain = ""
        }

        func parser(
            _ parser: XMLParser,
            didStartElement elementName: String,
            namespaceURI: String?,
            qualifiedName qName: String?,
            attributes attributeDict: [String: String]
        ) {
            if elementName == "tt" {
                if attributeDict["lrc:byModel"] == "true" {
                    self.byModel = true
                }
                return
            }
            if elementName == "p" {
                self.openLine()
                self.reading = .none
                self.lineStartMs = KyoTTMLParser.parseClockMs(attributeDict["begin"])
                self.lineEndMs = KyoTTMLParser.parseClockMs(attributeDict["end"])
                self.voice = attributeDict["ttm:agent"] ?? attributeDict["agent"]
                self.key = attributeDict["itunes:key"] ?? attributeDict["key"]
                return
            }
            if elementName == "translation" || elementName == "transliteration" {
                self.part = elementName == "translation" ? .translation : .pronunciation
                self.language = attributeDict["xml:lang"] ?? attributeDict["lang"] ?? ""
                return
            }
            if elementName == "text", self.part != .none, let target = attributeDict["for"], !target.isEmpty {
                self.openLine()
                self.reading = self.part
                self.key = target
                return
            }
            guard elementName == "span", !self.stack.isEmpty else { return }
            self.spanDepth += 1
            var role = attributeDict["ttm:role"] ?? attributeDict["role"]
            if role == nil {
                for (attrKey, attrValue) in attributeDict where attrKey.hasSuffix(":role") {
                    role = attrValue
                    break
                }
            }
            if role == "x-bg", self.backing == nil {
                let container = WordContainer()
                self.backing = container
                self.stack.append(container)
                self.bgDepth = self.spanDepth
                return
            }
            if self.currentWord != nil { return }
            let start = KyoTTMLParser.parseClockMs(attributeDict["begin"])
            let end = KyoTTMLParser.parseClockMs(attributeDict["end"])
            guard start >= 0 else { return }
            self.currentWord = ""
            self.wordStartMs = start
            self.wordEndMs = max(end, start)
            self.wordDepth = self.spanDepth
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            guard !self.stack.isEmpty else { return }
            if self.bgDepth > 0 {
                self.backingPlain.append(string)
            } else {
                self.plain.append(string)
            }
            if self.currentWord != nil {
                self.currentWord?.append(string)
                return
            }
            if !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return
            }
            if !string.isEmpty {
                self.topContainer?.spaced = true
            }
        }

        func parser(
            _ parser: XMLParser,
            didEndElement elementName: String,
            namespaceURI: String?,
            qualifiedName qName: String?
        ) {
            if elementName == "p" {
                self.finishLine()
                self.stack.removeAll()
                return
            }
            if elementName == "text", self.reading != .none {
                self.finishHeadText()
                self.stack.removeAll()
                self.reading = .none
                return
            }
            if elementName == "translation" || elementName == "transliteration" {
                self.part = .none
                return
            }
            guard elementName == "span", !self.stack.isEmpty else { return }
            if let wordBuffer = self.currentWord, self.spanDepth == self.wordDepth {
                let trimmed = wordBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if let into = self.topContainer, !trimmed.isEmpty {
                    let word = KyoLyricsWord(
                        text: trimmed,
                        startMs: self.wordStartMs,
                        endMs: self.wordEndMs,
                        joined: !into.words.isEmpty && !into.spaced
                    )
                    into.words.append(word)
                    into.spaced = false
                }
                self.currentWord = nil
                self.wordDepth = 0
            }
            if self.bgDepth > 0, self.spanDepth == self.bgDepth {
                if self.stack.count > 1 {
                    self.stack.removeLast()
                }
                self.bgDepth = 0
            }
            if self.spanDepth > 0 {
                self.spanDepth -= 1
            }
        }

        private func lineFromTimedWords(_ words: [KyoLyricsWord]) -> KyoLyricsLine? {
            guard !words.isEmpty else { return nil }
            // Guard: if a line-level TTML wrapped an entire multi-word sentence in a single span,
            // treat it as line-level so optional word emulation can still animate smoothly.
            if words.count == 1,
               words[0].text.rangeOfCharacter(from: .whitespacesAndNewlines) != nil {
                let start = words[0].startMs
                let end = max(words[0].endMs, start)
                return KyoLyricsTimingEngine.estimatedLine(text: words[0].text, startMs: start, gapMs: max(0, end - start))
            }
            let start = words[0].startMs
            let end = max(words[words.count - 1].endMs, start)
            return KyoLyricsLine(words: words, startMs: start, endMs: end, timing: .words)
        }

        private func splitInferredBacking(on line: KyoLyricsLine) {
            guard line.backing == nil, line.words.count >= 3 else { return }
            let words = line.words
            var splitIdx: Int?

            if words[words.count - 1].text.hasSuffix(")") {
                for idx in stride(from: words.count - 1, through: 1, by: -1) {
                    if words[idx].text.hasPrefix("(") {
                        splitIdx = idx
                        break
                    }
                }
            }

            if splitIdx == nil, self.byModel {
                let upper = CharacterSet.uppercaseLetters
                let lower = CharacterSet.lowercaseLetters
                let alnum = CharacterSet.alphanumerics
                for idx in 2..<words.count {
                    let prev = words[idx - 1].text
                    let curr = words[idx].text
                    guard let prevLast = prev.unicodeScalars.last, alnum.contains(prevLast) else { continue }
                    let scalars = Array(curr.unicodeScalars)
                    guard scalars.count >= 2 else { continue }
                    if upper.contains(scalars[0]) && lower.contains(scalars[1]) {
                        splitIdx = idx
                        break
                    }
                }
            }

            guard let split = splitIdx, split > 0, split < words.count else { return }
            let mainWords = Array(words[0..<split])
            let bgWords = Array(words[split..<words.count])
            guard !mainWords.isEmpty, !bgWords.isEmpty else { return }
            line.words = mainWords
            line.endMs = max(mainWords[mainWords.count - 1].endMs, line.startMs)
            let bgStart = bgWords[0].startMs
            let bgEnd = max(bgWords[bgWords.count - 1].endMs, bgStart)
            line.backing = KyoLyricsLine(
                words: bgWords,
                startMs: bgStart,
                endMs: bgEnd,
                align: line.align,
                timing: line.timing
            )
        }

        private func finishLine() {
            guard let main = self.stack.first else { return }
            let line: KyoLyricsLine
            if let timed = self.lineFromTimedWords(main.words) {
                line = timed
                if let bgWords = self.backing?.words, !bgWords.isEmpty {
                    line.backing = self.lineFromTimedWords(bgWords)
                }
            } else {
                let text = self.plain.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty, self.lineStartMs >= 0 else { return }
                let end = max(self.lineEndMs, self.lineStartMs)
                guard let estimated = KyoLyricsTimingEngine.estimatedLine(
                    text: text,
                    startMs: self.lineStartMs,
                    gapMs: max(0, end - self.lineStartMs)
                ) else { return }
                line = estimated
                let bgText = self.backingPlain.trimmingCharacters(in: .whitespacesAndNewlines)
                if !bgText.isEmpty {
                    line.backing = KyoLyricsTimingEngine.estimatedLine(
                        text: bgText,
                        startMs: self.lineStartMs,
                        gapMs: max(0, end - self.lineStartMs)
                    )
                }
            }
            if self.lineStartMs >= 0 {
                line.startMs = self.lineStartMs
            }
            if self.lineEndMs > line.startMs && line.backing == nil {
                line.endMs = self.lineEndMs
            }
            line.voice = self.voice
            self.splitInferredBacking(on: line)
            self.lines.append(line)
            self.keys.append(self.key)
        }

        private func finishHeadText() {
            guard let key = self.key, !key.isEmpty, let main = self.stack.first else { return }
            let isTranslation = self.reading == .translation
            let pieces = self.plain.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
            let text = HeadText(
                words: main.words,
                backingWords: self.backing?.words ?? [],
                plain: pieces.joined(separator: " ")
            )
            if isTranslation {
                if self.translations[self.language] == nil {
                    self.translations[self.language] = [:]
                    self.translationLanguages.append(self.language)
                }
                self.translations[self.language]?[key] = text
            } else {
                if self.pronunciations[self.language] == nil {
                    self.pronunciations[self.language] = [:]
                    self.pronunciationLanguages.append(self.language)
                }
                self.pronunciations[self.language]?[key] = text
            }
        }

        private static func bareText(_ text: String) -> String {
            let kept = CharacterSet.alphanumerics
            return String(text.lowercased().unicodeScalars.filter { kept.contains($0) })
        }

        private func pickTranslationLanguage(_ wanted: String?) -> String? {
            guard let wanted, !wanted.isEmpty else {
                return self.translationLanguages.first
            }
            let base = wanted.components(separatedBy: "-").first?.lowercased() ?? wanted.lowercased()
            if let exact = self.translationLanguages.first(where: { $0.caseInsensitiveCompare(wanted) == .orderedSame }) {
                return exact
            }
            return self.translationLanguages.first(where: {
                ($0.components(separatedBy: "-").first?.lowercased() ?? "") == base
            })
        }

        private func pickPronunciationLanguage() -> String? {
            if let latin = self.pronunciationLanguages.first(where: { $0.lowercased().hasSuffix("-latn") }) {
                return latin
            }
            return self.pronunciationLanguages.first
        }

        private static func spokenLine(words: [KyoLyricsWord], plain: String?, of line: KyoLyricsLine) -> KyoLyricsLine? {
            let result: KyoLyricsLine?
            if !words.isEmpty {
                result = KyoLyricsLine(
                    words: words,
                    startMs: line.startMs,
                    endMs: max(line.endMs, words.last?.endMs ?? line.endMs),
                    align: line.align,
                    timing: .words
                )
            } else if let plain, !plain.isEmpty {
                result = KyoLyricsTimingEngine.estimatedLine(
                    text: plain,
                    startMs: line.startMs,
                    gapMs: max(0, line.endMs - line.startMs)
                )
                result?.align = line.align
            } else {
                result = nil
            }
            guard let spoken = result,
                  self.bareText(spoken.plainText) != self.bareText(line.plainText) else {
                return nil
            }
            return spoken
        }

        func applyHeadMetadata(preferredTranslationLanguage: String?) {
            let transLang = self.pickTranslationLanguage(preferredTranslationLanguage)
            let pronLang = self.pickPronunciationLanguage()
            let transMap = transLang.flatMap { self.translations[$0] }
            let pronMap = pronLang.flatMap { self.pronunciations[$0] }
            guard (transMap?.isEmpty == false) || (pronMap?.isEmpty == false) else { return }

            for (index, line) in self.lines.enumerated() {
                guard let key = self.keys[index] else { continue }
                if let translation = transMap?[key]?.plain, !translation.isEmpty {
                    var spoken = line.plainText
                    if let backing = line.backing {
                        spoken += " " + backing.plainText
                    }
                    if Self.bareText(translation) != Self.bareText(spoken) {
                        line.translation = translation
                    }
                }
                if let pron = pronMap?[key] {
                    line.pronunciation = Self.spokenLine(words: pron.words, plain: pron.plain, of: line)
                    if let backing = line.backing, !pron.backingWords.isEmpty {
                        backing.pronunciation = Self.spokenLine(words: pron.backingWords, plain: nil, of: backing)
                    }
                }
            }
        }
    }
}

// MARK: - LRC & Enhanced LRC Parser

public enum KyoLRCParser {
    private static let lineStampRegex = try? NSRegularExpression(
        pattern: #"\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]"#
    )
    private static let inlineWordStampRegex = try? NSRegularExpression(
        pattern: #"<(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?>"#
    )
    private static let offsetRegex = try? NSRegularExpression(
        pattern: #"^\s*\[offset:\s*([+-]?\d+)\s*\]\s*$"#,
        options: [.caseInsensitive]
    )

    private static func timestampMs(minutes: Int, seconds: Int, fractionDigits: String?) -> Int {
        var fraction = 0
        if let digits = fractionDigits, !digits.isEmpty, let value = Int(digits) {
            switch digits.count {
            case 1: fraction = value * 100
            case 2: fraction = value * 10
            default: fraction = value
            }
        }
        return (minutes * 60 + seconds) * 1000 + fraction
    }

    private static func extractTimestamp(from string: NSString, match: NSTextCheckingResult) -> Int {
        let minutes = Int(string.substring(with: match.range(at: 1))) ?? 0
        let seconds = Int(string.substring(with: match.range(at: 2))) ?? 0
        let fractionRange = match.range(at: 3)
        let fraction = fractionRange.location != NSNotFound ? string.substring(with: fractionRange) : nil
        return self.timestampMs(minutes: minutes, seconds: seconds, fractionDigits: fraction)
    }

    public static func parseLines(_ lrc: String) -> [KyoLyricsLine]? {
        guard !lrc.isEmpty, let lineStampRegex = self.lineStampRegex else { return nil }

        var offsetMs = 0
        var stamped: [(ms: Int, rawBody: String)] = []

        for rawRow in lrc.components(separatedBy: .newlines) {
            let nsRow = rawRow as NSString
            let fullRange = NSRange(location: 0, length: nsRow.length)
            if let offsetMatch = self.offsetRegex?.firstMatch(in: rawRow, range: fullRange) {
                let rawOffset = nsRow.substring(with: offsetMatch.range(at: 1))
                offsetMs = Int(rawOffset) ?? 0
                continue
            }

            let matches = lineStampRegex.matches(in: rawRow, range: fullRange)
            var prefixEnd = 0
            var timestamps: [Int] = []
            for match in matches {
                if match.range.location != prefixEnd {
                    break
                }
                prefixEnd = NSMaxRange(match.range)
                let ms = max(0, self.extractTimestamp(from: nsRow, match: match) - offsetMs)
                timestamps.append(ms)
            }
            guard !timestamps.isEmpty else { continue }
            let body = nsRow.substring(from: prefixEnd).trimmingCharacters(in: .whitespaces)
            for ms in timestamps {
                stamped.append((ms: ms, rawBody: body))
            }
        }

        guard !stamped.isEmpty else { return nil }
        stamped.sort { $0.ms < $1.ms }

        // Check if this LRC contains real Enhanced LRC word/syllable <mm:ss.xx> timestamps.
        let hasInlineWordTiming = self.inlineWordStampRegex.map { regex in
            stamped.contains { entry in
                regex.firstMatch(in: entry.rawBody, range: NSRange(location: 0, length: (entry.rawBody as NSString).length)) != nil
            }
        } ?? false

        if !hasInlineWordTiming {
            return KyoLyricsTimingEngine.estimatedLines(
                starts: stamped.map(\.ms),
                texts: stamped.map(\.rawBody)
            )
        }

        var lines: [KyoLyricsLine] = []
        for index in stamped.indices {
            let startMs = stamped[index].ms
            let rawBody = stamped[index].rawBody
            let nextLineStart = index + 1 < stamped.count ? stamped[index + 1].ms : 0
            let trimmed = rawBody.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed == "♪" || trimmed == "♫" {
                continue
            }
            if let enhancedLine = self.parseEnhancedLine(
                rawBody: rawBody,
                lineStartMs: startMs,
                nextLineStartMs: nextLineStart,
                offsetMs: offsetMs
            ) {
                lines.append(enhancedLine)
            } else {
                let gap = nextLineStart > startMs ? nextLineStart - startMs : 0
                if let fallback = KyoLyricsTimingEngine.estimatedLine(text: trimmed, startMs: startMs, gapMs: gap) {
                    lines.append(fallback)
                }
            }
        }
        return lines.isEmpty ? nil : lines
    }

    private static func parseEnhancedLine(
        rawBody: String,
        lineStartMs: Int,
        nextLineStartMs: Int,
        offsetMs: Int
    ) -> KyoLyricsLine? {
        guard let inlineRegex = self.inlineWordStampRegex else { return nil }
        let nsBody = rawBody as NSString
        let matches = inlineRegex.matches(in: rawBody, range: NSRange(location: 0, length: nsBody.length))
        guard !matches.isEmpty else { return nil }

        var words: [KyoLyricsWord] = []
        var spaced = true

        // Optional untimed lead segment before first <mm:ss.xx> tag inherits lineStartMs.
        if matches[0].range.location > 0 {
            let leadRaw = nsBody.substring(to: matches[0].range.location)
            let leadTrimmed = leadRaw.trimmingCharacters(in: .whitespaces)
            let firstTagMs = max(lineStartMs, self.extractTimestamp(from: nsBody, match: matches[0]) - offsetMs)
            if !leadTrimmed.isEmpty {
                words.append(KyoLyricsWord(text: leadTrimmed, startMs: lineStartMs, endMs: firstTagMs, joined: false))
                spaced = leadRaw.last?.isWhitespace == true
            }
        }

        for index in matches.indices {
            let match = matches[index]
            let tagStart = max(0, self.extractTimestamp(from: nsBody, match: match) - offsetMs)
            let textFrom = NSMaxRange(match.range)
            let textTo = index + 1 < matches.count ? matches[index + 1].range.location : nsBody.length
            let segment = textTo > textFrom ? nsBody.substring(with: NSRange(location: textFrom, length: textTo - textFrom)) : ""

            let hasLeadingSpace = segment.first?.isWhitespace == true
            let hasTrailingSpace = segment.last?.isWhitespace == true
            let trimmed = segment.trimmingCharacters(in: .whitespaces)

            let nextStart: Int
            if index + 1 < matches.count {
                nextStart = max(tagStart, self.extractTimestamp(from: nsBody, match: matches[index + 1]) - offsetMs)
            } else {
                let estimatedEnd = tagStart + max(350, KyoLyricsTimingEngine.letterCount(in: trimmed) * 80 + 250)
                if nextLineStartMs > tagStart {
                    nextStart = min(nextLineStartMs, estimatedEnd)
                } else {
                    nextStart = estimatedEnd
                }
            }

            if !trimmed.isEmpty {
                // Split internal spaces if an author put multiple words under one tag.
                let subTokens = trimmed.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
                if subTokens.count == 1 {
                    let isJoined = !words.isEmpty && !spaced && !hasLeadingSpace
                    words.append(KyoLyricsWord(text: subTokens[0], startMs: tagStart, endMs: max(tagStart, nextStart), joined: isJoined))
                } else {
                    let span = max(1, nextStart - tagStart)
                    let weights = subTokens.map { max(1, KyoLyricsTimingEngine.letterCount(in: $0) + 2) }
                    let sum = weights.reduce(0, +)
                    var cursor = Double(tagStart)
                    for (subIndex, subToken) in subTokens.enumerated() {
                        let start = Int(cursor)
                        cursor += Double(span) * Double(weights[subIndex]) / Double(sum)
                        let end = max(start, Int(cursor))
                        let isJoined = subIndex == 0 && !words.isEmpty && !spaced && !hasLeadingSpace
                        words.append(KyoLyricsWord(text: subToken, startMs: start, endMs: end, joined: isJoined))
                    }
                }
                spaced = hasTrailingSpace
            } else if !segment.isEmpty {
                // Standalone closing timestamp tag (e.g. `<00:15.20>` at end of line) terminates previous word.
                if !words.isEmpty {
                    words[words.count - 1].endMs = max(words[words.count - 1].startMs, tagStart)
                }
                spaced = true
            } else if !words.isEmpty {
                words[words.count - 1].endMs = max(words[words.count - 1].startMs, tagStart)
            }
        }

        guard !words.isEmpty else { return nil }
        let start = min(lineStartMs, words[0].startMs)
        let end = max(start, words[words.count - 1].endMs)
        return KyoLyricsLine(words: words, startMs: start, endMs: end, timing: .words)
    }
}

// MARK: - YRC Parser (word-timed format)

public enum KyoYRCParser {
    private static let headerRegex = try? NSRegularExpression(pattern: #"^\[(\d+),(\d+)\]"#)
    private static let pieceRegex = try? NSRegularExpression(pattern: #"\((\d+),(\d+),-?\d+\)"#)

    public static func parseLines(_ yrc: String) -> [KyoLyricsLine]? {
        guard !yrc.isEmpty, let headerRegex = self.headerRegex, let pieceRegex = self.pieceRegex else {
            return nil
        }
        var lines: [KyoLyricsLine] = []
        for row in yrc.components(separatedBy: "\n") {
            let nsRow = row as NSString
            guard let head = headerRegex.firstMatch(in: row, range: NSRange(location: 0, length: nsRow.length)) else {
                continue
            }
            let tailStart = NSMaxRange(head.range)
            let pieces = pieceRegex.matches(in: row, range: NSRange(location: tailStart, length: nsRow.length - tailStart))
            var words: [KyoLyricsWord] = []
            var openIndex: Int?
            var spaced = true

            for idx in pieces.indices {
                let from = NSMaxRange(pieces[idx].range)
                let to = idx + 1 < pieces.count ? pieces[idx + 1].range.location : nsRow.length
                let raw = nsRow.substring(with: NSRange(location: from, length: to - from))
                let text = raw.trimmingCharacters(in: .whitespaces)
                let start = Int(nsRow.substring(with: pieces[idx].range(at: 1))) ?? 0
                let dur = Int(nsRow.substring(with: pieces[idx].range(at: 2))) ?? 0
                let end = start + max(0, dur)
                let unspaced = KyoLyricsTimingEngine.isUnspacedScript(text)

                if !text.isEmpty, let currentOpen = openIndex, !unspaced {
                    words[currentOpen].text.append(text)
                    words[currentOpen].endMs = max(words[currentOpen].endMs, end)
                } else if !text.isEmpty {
                    words.append(KyoLyricsWord(text: text, startMs: start, endMs: end, joined: !spaced && !words.isEmpty))
                    openIndex = unspaced ? nil : (words.count - 1)
                    spaced = false
                }
                if raw.count > text.count || text.isEmpty {
                    openIndex = nil
                    spaced = true
                }
            }

            guard !words.isEmpty else { continue }
            let lineStart = Int(nsRow.substring(with: head.range(at: 1))) ?? words[0].startMs
            let lineDur = Int(nsRow.substring(with: head.range(at: 2))) ?? 0
            lines.append(KyoLyricsLine(
                words: words,
                startMs: lineStart,
                endMs: max(lineStart + lineDur, words[words.count - 1].endMs),
                timing: .words
            ))
        }
        return lines.isEmpty ? nil : lines
    }
}

// MARK: - Richsync Parser (word-timed JSON format)

public enum KyoRichsyncParser {
    private static func ms(from value: Any?) -> Int {
        if let number = value as? NSNumber {
            return Int((number.doubleValue * 1000.0).rounded())
        }
        if let text = value as? String, let doubleVal = Double(text) {
            return Int((doubleVal * 1000.0).rounded())
        }
        return 0
    }

    public static func parseLines(from jsonArray: [[String: Any]]) -> [KyoLyricsLine]? {
        var lines: [KyoLyricsLine] = []
        for entry in jsonArray {
            let lineStart = self.ms(from: entry["ts"])
            let lineEnd = self.ms(from: entry["te"])
            guard let parts = entry["l"] as? [[String: Any]] else { continue }

            var words: [KyoLyricsWord] = []
            var open = false
            var spaced = true
            var lastClosed = false
            for part in parts {
                guard let text = part["c"] as? String else { continue }
                let at = lineStart + self.ms(from: part["o"])
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    if !words.isEmpty && !lastClosed {
                        words[words.count - 1].endMs = max(at, words[words.count - 1].startMs)
                        lastClosed = true
                    }
                    open = false
                    spaced = true
                    continue
                }
                if open && !KyoLyricsTimingEngine.isUnspacedScript(trimmed) && !words.isEmpty {
                    words[words.count - 1].text.append(trimmed)
                    continue
                }
                if !words.isEmpty && !lastClosed {
                    words[words.count - 1].endMs = max(at, words[words.count - 1].startMs)
                }
                words.append(KyoLyricsWord(
                    text: trimmed,
                    startMs: at,
                    endMs: max(lineEnd, at),
                    joined: !spaced && !words.isEmpty
                ))
                open = !KyoLyricsTimingEngine.isUnspacedScript(trimmed)
                spaced = false
                lastClosed = false
            }

            guard !words.isEmpty else { continue }
            lines.append(KyoLyricsLine(
                words: words,
                startMs: lineStart,
                endMs: max(lineEnd, words[words.count - 1].endMs),
                timing: .words
            ))
        }
        return lines.isEmpty ? nil : lines
    }
}
