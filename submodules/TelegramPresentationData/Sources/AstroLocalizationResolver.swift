import Foundation

/// Resolution for fork strings. The app-selected pack takes priority over its fallback;
/// the app bundle is queried for the same language explicitly, not the device language.
enum KyoGramLocalization {
    static func canonicalTag(_ code: String) -> String? {
        let tag = code.lowercased().replacingOccurrences(of: "_", with: "-")
        let parts = tag.split(separator: "-", omittingEmptySubsequences: false)
        guard !tag.isEmpty, tag.utf8.count <= 64, parts.allSatisfy({
            !$0.isEmpty && $0.utf8.allSatisfy { (97 ... 122).contains($0) || (48 ... 57).contains($0) }
        }) else { return nil }
        return tag
    }

    static func fallbackTags(_ code: String) -> [String] {
        guard let tag = canonicalTag(code) else { return [] }
        var components = tag.split(separator: "-")
        var result: [String] = []
        while !components.isEmpty {
            result.append(components.joined(separator: "-"))
            components.removeLast()
        }
        return result
    }

    private static let argumentPattern = try! NSRegularExpression(pattern: #"\{([0-9]+)\}"#)

    /// Reorderable placeholders, with no format directives or recursive interpolation of data.
    static func interpolate(_ value: String, arguments: [String]) -> String? {
        if arguments.isEmpty { return value }
        let source = value as NSString
        let matches = argumentPattern.matches(in: value, range: NSRange(location: 0, length: source.length))
        var seen = Set<Int>()
        var result = ""
        var start = 0
        for match in matches {
            guard let index = Int(source.substring(with: match.range(at: 1))), arguments.indices.contains(index) else { return nil }
            seen.insert(index)
            result += source.substring(with: NSRange(location: start, length: match.range.location - start))
            result += arguments[index]
            start = NSMaxRange(match.range)
        }
        guard seen.count == arguments.count else { return nil }
        return result + source.substring(from: start)
    }

    static func resolve(key: String, english: String, russian: String, arguments: [String], primary: String, primaryStrings: [String: String], secondary: String?, secondaryStrings: [String: String], bundled: (String, String) -> String?) -> (text: String, languageTag: String) {
        let resourceKey = "KyoGram." + key
        var visited = Set<String>()

        func resolved(_ value: String?) -> String? {
            guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return interpolate(value, arguments: arguments)
        }

        func selected(code: String, strings: [String: String]) -> (String, String)? {
            let tags = fallbackTags(code)
            if let tag = tags.first, let value = resolved(strings[resourceKey]) { return (value, tag) }
            for tag in tags where visited.insert(tag).inserted {
                if let value = resolved(bundled(tag, resourceKey)) { return (value, tag) }
            }
            switch tags.last {
            case "en": return resolved(english).map { ($0, "en") }
            case "ru": return resolved(russian).map { ($0, "ru") }
            default: return nil
            }
        }

        if let value = selected(code: primary, strings: primaryStrings) { return value }
        if let secondary, let value = selected(code: secondary, strings: secondaryStrings) { return value }
        return (resolved(bundled("en", resourceKey)) ?? interpolate(english, arguments: arguments) ?? english, "en")
    }
}

