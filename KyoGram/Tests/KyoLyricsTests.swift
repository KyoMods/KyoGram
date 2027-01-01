import Foundation
import XCTest
#if canImport(KyoLyricsCore)
import KyoLyricsCore
#endif

final class KyoLyricsTests: XCTestCase {
    func testRealWordTimingNeverEmulatesEvenWhenToggleIsOff() {
        XCTAssertEqual(KyoLyricsTimingEngine.displayMode(for: .words, emulateWords: true), .realWordSweep)
        XCTAssertEqual(KyoLyricsTimingEngine.displayMode(for: .words, emulateWords: false), .realWordSweep)
        XCTAssertTrue(KyoLyricsTimingEngine.shouldSweepWords(for: .words, emulateWords: true))
        XCTAssertTrue(KyoLyricsTimingEngine.shouldSweepWords(for: .words, emulateWords: false))

        XCTAssertEqual(KyoLyricsTimingEngine.displayMode(for: .line, emulateWords: true), .emulatedWordSweep)
        XCTAssertEqual(KyoLyricsTimingEngine.displayMode(for: .line, emulateWords: false), .wholeLineHighlight)
        XCTAssertTrue(KyoLyricsTimingEngine.shouldSweepWords(for: .line, emulateWords: true))
        XCTAssertFalse(KyoLyricsTimingEngine.shouldSweepWords(for: .line, emulateWords: false))

        XCTAssertEqual(KyoLyricsTimingEngine.displayMode(for: .none, emulateWords: true), .plain)
        XCTAssertEqual(KyoLyricsTimingEngine.displayMode(for: .none, emulateWords: false), .plain)
        XCTAssertFalse(KyoLyricsTimingEngine.shouldSweepWords(for: .none, emulateWords: true))
        XCTAssertFalse(KyoLyricsTimingEngine.shouldSweepWords(for: .none, emulateWords: false))
    }

    func testTTMLClockParsing() {
        XCTAssertEqual(KyoTTMLParser.parseClockMs("00:01:02.500"), 62_500)
        XCTAssertEqual(KyoTTMLParser.parseClockMs("1:23.45"), 83_450)
        XCTAssertEqual(KyoTTMLParser.parseClockMs("12.5s"), 12_500)
        XCTAssertEqual(KyoTTMLParser.parseClockMs("750ms"), 750)
        XCTAssertEqual(KyoTTMLParser.parseClockMs("5"), 5_000)
        XCTAssertEqual(KyoTTMLParser.parseClockMs(""), -1)
        XCTAssertEqual(KyoTTMLParser.parseClockMs("invalid"), -1)
        XCTAssertEqual(KyoTTMLParser.parseClockMs("1:2:3:4"), -1)
    }

    func testTTMLWordAndSyllableParsingWithBackingAndDuets() throws {
        let xml = """
        <tt xmlns="http://www.w3.org/ns/ttml" xmlns:ttm="http://www.w3.org/ns/ttml#metadata" xmlns:itunes="http://music.apple.com/lyric-ttml-internal">
          <head>
            <translations>
              <translation xml:lang="ru">
                <text for="L1">Привет мир</text>
              </translation>
            </translations>
          </head>
          <body>
            <div>
              <p begin="0:01.000" end="0:03.200" ttm:agent="v1" itunes:key="L1"><span begin="0:01.000" end="0:01.400">Hel</span><span begin="0:01.400" end="0:01.800">lo</span> <span begin="0:01.900" end="0:02.600">world</span> <span ttm:role="x-bg"><span begin="0:02.600" end="0:03.200">(yeah)</span></span></p>
              <p begin="0:04.000" end="0:06.000" ttm:agent="v2" itunes:key="L2"><span begin="0:04.000" end="0:05.000">Answer</span> <span begin="0:05.000" end="0:06.000">back</span></p>
            </div>
          </body>
        </tt>
        """
        let lines = try XCTUnwrap(KyoTTMLParser.parseLines(xml, preferredTranslationLanguage: "ru"))
        XCTAssertEqual(lines.count, 2)

        let first = lines[0]
        XCTAssertEqual(first.timing, .words)
        XCTAssertEqual(first.align, .leading)
        XCTAssertEqual(first.words.count, 3)
        XCTAssertEqual(first.words[0].text, "Hel")
        XCTAssertFalse(first.words[0].joined)
        XCTAssertEqual(first.words[1].text, "lo")
        XCTAssertTrue(first.words[1].joined)
        XCTAssertEqual(first.words[2].text, "world")
        XCTAssertFalse(first.words[2].joined)
        XCTAssertEqual(first.plainText, "Hello world")
        XCTAssertEqual(first.translation, "Привет мир")
        XCTAssertEqual(first.backing?.plainText, "(yeah)")
        XCTAssertEqual(first.backing?.timing, .words)

        let second = lines[1]
        XCTAssertEqual(second.timing, .words)
        XCTAssertEqual(second.align, .trailing)
        XCTAssertEqual(second.plainText, "Answer back")
        XCTAssertEqual(KyoLyricsTimingEngine.finestTiming(in: lines), .words)
    }

    func testTTMLLineOnlyFallsBackToEstimatedLineTiming() throws {
        let xml = """
        <tt>
          <body>
            <div>
              <p begin="0:05.000" end="0:08.000">Simple line without word spans</p>
            </div>
          </body>
        </tt>
        """
        let lines = try XCTUnwrap(KyoTTMLParser.parseLines(xml))
        XCTAssertEqual(lines.count, 1)
        XCTAssertEqual(lines[0].timing, .line)
        XCTAssertEqual(lines[0].words.count, 5)
        XCTAssertEqual(lines[0].startMs, 5_000)
        XCTAssertTrue(lines[0].words.last!.endMs <= 8_000)
    }

    func testStandardLRCUsesProportionalWordWeightsAndLineTiming() throws {
        let lrc = """
        [ti:Sample]
        [ar:Artist]
        [offset:100]
        [00:10.10] I am extraordinary
        [00:14.10] ♪
        [00:20.10][01:00.10] Repeat chorus
        """
        let lines = try XCTUnwrap(KyoLRCParser.parseLines(lrc))
        XCTAssertEqual(lines.count, 3)
        XCTAssertEqual(KyoLyricsTimingEngine.finestTiming(in: lines), .line)

        let first = lines[0]
        XCTAssertEqual(first.timing, .line)
        XCTAssertEqual(first.startMs, 10_000)
        XCTAssertEqual(first.words.map(\.text), ["I", "am", "extraordinary"])
        let shortDur = first.words[0].endMs - first.words[0].startMs
        let longDur = first.words[2].endMs - first.words[2].startMs
        XCTAssertGreaterThan(longDur, shortDur * 2)

        // Multi-timestamp line expands into two sorted occurrences.
        XCTAssertEqual(lines[1].startMs, 20_000)
        XCTAssertEqual(lines[2].startMs, 60_000)
        XCTAssertEqual(lines[1].plainText, "Repeat chorus")
        XCTAssertEqual(lines[2].plainText, "Repeat chorus")
    }

    func testEnhancedLRCParsesRealWordAndSyllableTimingsWithoutEmulation() throws {
        let enhanced = """
        [00:10.00] <00:10.00>Hel<00:10.25>lo <00:10.60>world <00:11.20>tonight<00:12.00>
        [00:13.00] <00:13.00>Second <00:13.70>line
        """
        let lines = try XCTUnwrap(KyoLRCParser.parseLines(enhanced))
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0].timing, .words)
        XCTAssertEqual(lines[1].timing, .words)
        XCTAssertEqual(lines[0].words.map(\.text), ["Hel", "lo", "world", "tonight"])
        XCTAssertFalse(lines[0].words[0].joined)
        XCTAssertTrue(lines[0].words[1].joined)
        XCTAssertFalse(lines[0].words[2].joined)
        XCTAssertEqual(lines[0].words[0].startMs, 10_000)
        XCTAssertEqual(lines[0].words[0].endMs, 10_250)
        XCTAssertEqual(lines[0].words[3].endMs, 12_000)
        XCTAssertEqual(lines[0].plainText, "Hello world tonight")
        // Verify real enhanced LRC stays .realWordSweep even with emulateWords = false.
        XCTAssertEqual(KyoLyricsTimingEngine.displayMode(for: lines[0].timing, emulateWords: false), .realWordSweep)
    }

    func testYRCAndRichsyncProduceRealWordTiming() throws {
        let yrc = "[1000,2500](1000,500,0)Good (1500,1000,0)morning"
        let yrcLines = try XCTUnwrap(KyoYRCParser.parseLines(yrc))
        XCTAssertEqual(yrcLines.count, 1)
        XCTAssertEqual(yrcLines[0].timing, .words)
        XCTAssertEqual(yrcLines[0].plainText, "Good morning")
        XCTAssertEqual(yrcLines[0].words[1].startMs, 1500)
        XCTAssertEqual(yrcLines[0].words[1].endMs, 2500)

        let richsync: [[String: Any]] = [[
            "ts": 5.0,
            "te": 7.5,
            "l": [
                ["c": "Stay", "o": 0.0],
                ["c": " ", "o": 0.8],
                ["c": "close", "o": 1.0]
            ]
        ]]
        let richLines = try XCTUnwrap(KyoRichsyncParser.parseLines(from: richsync))
        XCTAssertEqual(richLines.count, 1)
        XCTAssertEqual(richLines[0].timing, .words)
        XCTAssertEqual(richLines[0].plainText, "Stay close")
        XCTAssertEqual(richLines[0].words[0].startMs, 5_000)
        XCTAssertEqual(richLines[0].words[0].endMs, 5_800)
        XCTAssertEqual(richLines[0].words[1].startMs, 6_000)
    }

    func testTitleNormalizationCleansNoiseTagsAndSplitsEmbeddedArtist() {
        XCTAssertEqual(
            KyoLyricsTitleNormalizer.stripNoiseTags("Midnight City (Official Music Video) [2021 Remaster].mp3"),
            "Midnight City"
        )
        XCTAssertEqual(
            KyoLyricsTitleNormalizer.stripNoiseTags("Track Name (prod. Metro Boomin) [HQ]"),
            "Track Name"
        )
        XCTAssertEqual(
            KyoLyricsTitleNormalizer.stripFeatAndBrackets("Starboy (feat. Daft Punk)"),
            "Starboy"
        )
        XCTAssertEqual(KyoLyricsTitleNormalizer.leadArtist("Daft Punk & Pharrell Williams"), "Daft Punk")

        let embedded = KyoLyricsQuery(
            trackKey: "k1",
            title: "ONDA ANDAR - KIDSCRY2DAY (Official Audio)",
            artist: "Music Channel",
            durationSeconds: 134
        )
        let candidates = KyoLyricsTitleNormalizer.candidateQueries(for: embedded)
        XCTAssertFalse(candidates.isEmpty)
        XCTAssertEqual(candidates[0].artist, "ONDA ANDAR")
        XCTAssertEqual(candidates[0].title, "KIDSCRY2DAY")

        // Must NOT split "Part 2 - Finale" as artist "Part 2".
        let partQuery = KyoLyricsQuery(trackKey: "k2", title: "Part 2 - Finale", artist: "Composer")
        let partCandidates = KyoLyricsTitleNormalizer.candidateQueries(for: partQuery)
        XCTAssertEqual(partCandidates[0].title, "Part 2 - Finale")
        XCTAssertEqual(partCandidates[0].artist, "Composer")
    }

    func testUnspacedScriptsAndRTLDetection() {
        XCTAssertTrue(KyoLyricsTimingEngine.isUnspacedScript("東京タワー"))
        XCTAssertFalse(KyoLyricsTimingEngine.isUnspacedScript("Hello World"))
        let cjkPieces = KyoLyricsTimingEngine.pieces(of: "東京ABC")
        XCTAssertEqual(cjkPieces.map(\.text), ["東", "京", "ABC"])
        XCTAssertFalse(cjkPieces[0].joined)
        XCTAssertTrue(cjkPieces[1].joined)
        XCTAssertTrue(cjkPieces[2].joined)

        XCTAssertTrue(KyoLyricsTimingEngine.readsRightToLeft("مرحبا بالعالم"))
        XCTAssertFalse(KyoLyricsTimingEngine.readsRightToLeft("Hello مرحبا"))
    }
}
