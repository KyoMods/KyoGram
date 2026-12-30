import Foundation

/// A bounded text-only export. It does not contain chat, account, or author identifiers.
public struct KyoChatExcerpt: Equatable {
    public struct Row: Equatable {
        public let id: Int32
        public let timestamp: Int32
        public let isOutgoing: Bool
        public let text: String

        public init(id: Int32, timestamp: Int32, isOutgoing: Bool, text: String) {
            self.id = id
            self.timestamp = timestamp
            self.isOutgoing = isOutgoing
            self.text = text
        }
    }

    public static let maximumMessages = 10
    public static let maximumTextBytes = 12 * 1024
    public let rows: [Row]

    public init?(rows: [Row]) {
        guard !rows.isEmpty, rows.count <= Self.maximumMessages,
              Set(rows.map { $0.id }).count == rows.count else { return nil }
        var remaining = Self.maximumTextBytes
        for row in rows {
            guard row.id > 0, row.timestamp > 0,
                  !row.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  row.text.unicodeScalars.allSatisfy({ scalar in
                      let value = scalar.value
                      let isBidiControl = (0x202a ... 0x202e).contains(value) || (0x2066 ... 0x2069).contains(value)
                      return !isBidiControl && ([UInt32(9), 10, 13].contains(value) || (value >= 32 && !(0x7f ... 0x9f).contains(value)))
                  }) else { return nil }
            let bytes = row.text.utf8.count
            guard bytes <= remaining else { return nil }
            remaining -= bytes
        }
        self.rows = rows.sorted {
            ($0.timestamp, $0.id) < ($1.timestamp, $1.id)
        }
    }

    public func json() -> Data? {
        let dates = ISO8601DateFormatter()
        let messages: [[String: Any]] = self.rows.enumerated().map { index, row in
            return [
                "id": index + 1,
                "type": "message",
                "date": dates.string(from: Date(timeIntervalSince1970: TimeInterval(row.timestamp))),
                "date_unixtime": String(row.timestamp),
                "text": row.text,
                "text_entities": [["type": "plain", "text": row.text]]
            ]
        }
        let document: [String: Any] = ["name": "Chat excerpt", "messages": messages]
        return try? JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys])
    }

    public func html(languageTag: String = "en", title: String = "Chat excerpt", outgoing: String = "Outgoing", incoming: String = "Incoming") -> Data {
        let dates = ISO8601DateFormatter()
        let messages = self.rows.enumerated().map { index, row in
            let time = dates.string(from: Date(timeIntervalSince1970: TimeInterval(row.timestamp)))
            let direction = Self.escapedHTML(row.isOutgoing ? outgoing : incoming)
            return """
            <article id="message\(index + 1)"><header>\(direction) · <time datetime="\(time)">\(time)</time></header><p>\(Self.escapedHTML(row.text))</p></article>
            """
        }.joined(separator: "\n")
        return Data("""
        <!doctype html>
        <html lang="\(Self.escapedHTML(languageTag))"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
        <title>\(Self.escapedHTML(title))</title>
        <style>body{margin:2rem auto;padding:0 1rem;max-width:48rem;font:1rem system-ui}article{padding:1rem;margin:1rem 0;border:1px solid #bbb;border-radius:.75rem}header{font-size:.875rem}p{white-space:pre-wrap;overflow-wrap:anywhere;unicode-bidi:plaintext}</style>
        <main><h1>\(Self.escapedHTML(title))</h1>
        \(messages)
        </main></html>
        """.utf8)
    }

    private static func escapedHTML(_ value: String) -> String {
        return value.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}
