import Foundation
import XCTest

final class AstroLocalizationTests: XCTestCase {
    private let key = "Test.Line"
    private let storedKey = "KyoGram.Test.Line"

    private func selection(_ primary: String, _ secondary: String? = nil, primaryStrings: [String: String] = [:], secondaryStrings: [String: String] = [:], bundle: [String: String] = [:]) -> (text: String, languageTag: String) {
        KyoGramLocalization.resolve(
            key: key,
            english: "English line",
            russian: "Русская строка",
            arguments: [],
            primary: primary,
            primaryStrings: primaryStrings,
            secondary: secondary,
            secondaryStrings: secondaryStrings,
            bundled: { tag, key in key == self.storedKey ? bundle[tag] : nil }
        )
    }

    func testAppPrimaryAndSecondaryPacks() {
        XCTAssertEqual(selection("RU_ru", "en").text, "Русская строка")
        XCTAssertEqual(selection("en-US", "ru", secondaryStrings: [storedKey: "Вторичный"]).text, "English line")
        XCTAssertEqual(selection("custom-pack", "ru", secondaryStrings: [storedKey: "Вторичный"]).text, "Вторичный")
        XCTAssertEqual(selection("tt", primaryStrings: [storedKey: "Татарча"], bundle: ["tt": "Встроенный"]).text, "Татарча")
        XCTAssertEqual(selection("unknown").languageTag, "en")
    }

    func testRegionalResourcePrecedenceAndEnglishFallback() {
        let translations = ["pt": "Português", "pt-br": "Brasil", "en": "Pack English"]
        XCTAssertEqual(selection("pt_BR", "ru", bundle: translations).text, "Brasil")
        XCTAssertEqual(selection("pt-PT", "ru", bundle: translations).text, "Português")
        XCTAssertEqual(selection("missing", "unknown", bundle: translations).text, "Pack English")
        XCTAssertEqual(selection("de", "ru", bundle: ["de": "  "]).text, "Русская строка")
        XCTAssertEqual(selection("zh-Hans-CN", bundle: ["zh-hans": "简体"]).languageTag, "zh-hans")
    }

    func testTagsCannotAddressOtherBundlePaths() {
        XCTAssertEqual(KyoGramLocalization.fallbackTags("zh-Hant-TW"), ["zh-hant-tw", "zh-hant", "zh"])
        for code in ["../ru", "ru/../en", "-ru", "ru--en", "ru?", "РУ", "", String(repeating: "a", count: 65)] {
            XCTAssertTrue(KyoGramLocalization.fallbackTags(code).isEmpty)
            XCTAssertEqual(selection(code, primaryStrings: [storedKey: "Rejected"]).text, "English line")
        }
    }

    func testArgumentsCanReorderAndDoNotInterpretInsertedText() {
        XCTAssertEqual(KyoGramLocalization.interpolate("{1}, {0}, {1} — 100%", arguments: ["{1}", "🦊"]), "🦊, {1}, 🦊 — 100%")
        XCTAssertNil(KyoGramLocalization.interpolate("Missing {1}", arguments: ["A", "B"]))
        XCTAssertNil(KyoGramLocalization.interpolate("Wrong {2}", arguments: ["A"]))
        XCTAssertNil(KyoGramLocalization.interpolate("No arguments", arguments: ["A"]))
    }

    func testInvalidArgumentsFallThroughToSourceLanguage() {
        let selection = KyoGramLocalization.resolve(
            key: key, english: "Call {0}?", russian: "Позвонить {0}?", arguments: ["(🦊) {0}"],
            primary: "ru", primaryStrings: [storedKey: "Ошибка {9}"], secondary: nil, secondaryStrings: [:],
            bundled: { _, _ in "Ошибка без аргумента" }
        )
        XCTAssertEqual(selection.text, "Позвонить (🦊) {0}?")
        XCTAssertEqual(selection.languageTag, "ru")
    }
}
