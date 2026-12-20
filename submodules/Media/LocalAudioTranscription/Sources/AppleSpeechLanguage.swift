import Foundation

// An unsupported SFSpeechRecognizer locale can silently become the keyboard language. Only
// instantiate recognizers from the advertised list, never an unrelated fallback language.
enum AppleSpeechLanguage {
    private static func parts(_ value: String) -> [String] {
        let tag = value.components(separatedBy: "@")[0].replacingOccurrences(of: "_", with: "-")
        return tag.lowercased().split(separator: "-").map(String.init)
    }

    static func sameLocale(_ lhs: String, _ rhs: String) -> Bool {
        return parts(lhs) == parts(rhs)
    }

    static func resolve(requested: String, base: String, preferred: [String], supported: [String]) -> (language: String, candidates: [String]) {
        let direct = candidates(requested: requested, preferred: preferred, supported: supported)
        // Custom Telegram language packs can have synthetic codes, e.g. en-custom.
        // Use the pack's explicit base only when the chosen code has no advertised recognizer.
        if direct.isEmpty && !base.isEmpty && !sameLocale(requested, base) {
            let fallback = candidates(requested: base, preferred: preferred, supported: supported)
            if !fallback.isEmpty {
                return (base, fallback)
            }
        }
        return (requested, direct)
    }

    static func candidates(requested: String, preferred: [String], supported: [String]) -> [String] {
        let wanted = parts(requested)
        guard let language = wanted.first else { return [] }
        let matches = supported.filter { identifier in
            let candidate = parts(identifier)
            // A region or script explicitly selected by the user must not drift.
            return candidate.first == language && wanted.dropFirst().allSatisfy { candidate.dropFirst().contains($0) }
        }
        let preferences = [wanted] + preferred.map(parts)
        func rank(_ identifier: String) -> Int {
            return preferences.firstIndex(of: parts(identifier)) ?? preferences.count
        }
        return matches.sorted { (rank($0), $0) < (rank($1), $1) }
    }
}
