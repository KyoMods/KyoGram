import Foundation

// Run on macOS or Linux with the unmodified production AppleSpeechLanguage.swift.
@main
struct AppleSpeechLanguageTests {
    static func main() {
        let supported = ["zh-Hant-TW", "zh-Hans-CN", "en_US", "en_GB", "ru_RU", "pt-BR"]
        func candidates(_ lang: String, preferred: [String] = []) -> [String] {
            AppleSpeechLanguage.candidates(requested: lang, preferred: preferred, supported: supported)
        }
        precondition(candidates("ru", preferred: ["en-US"]) == ["ru_RU"])
        precondition(candidates("en", preferred: ["en-GB"]) == ["en_GB", "en_US"])
        precondition(candidates("en-US") == ["en_US"])
        precondition(candidates("zh-Hant") == ["zh-Hant-TW"])
        precondition(candidates("pt-PT").isEmpty)
        precondition(candidates("xx", preferred: ["en-US"]).isEmpty)
        precondition(candidates("").isEmpty)
        precondition(candidates("zh-TW") == ["zh-Hant-TW"])
        precondition(AppleSpeechLanguage.sameLocale("en_US", "en-US"))
        let custom = AppleSpeechLanguage.resolve(requested: "ru-custom", base: "ru", preferred: ["en-US"], supported: supported)
        precondition(custom.language == "ru" && custom.candidates == ["ru_RU"])
        let selected = AppleSpeechLanguage.resolve(requested: "ru", base: "en", preferred: ["en-US"], supported: supported)
        precondition(selected.language == "ru" && selected.candidates == ["ru_RU"])
        let unsupported = AppleSpeechLanguage.resolve(requested: "xx", base: "yy", preferred: ["en-US"], supported: supported)
        precondition(unsupported.language == "xx" && unsupported.candidates.isEmpty)
        print("12 Apple speech locale cases passed")
    }
}
