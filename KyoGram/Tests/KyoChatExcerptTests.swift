import Foundation
import XCTest
@testable import KyoSettings

final class KyoChatExcerptTests: XCTestCase {
    private func row(_ id: Int32 = 1, _ time: Int32 = 101, _ text: String = "Hi") -> KyoChatExcerpt.Row {
        return .init(id: id, timestamp: time, isOutgoing: true, text: text)
    }

    func testBoundsCountAndUTF8BytesAndRejectsDuplicateRows() {
        XCTAssertNil(KyoChatExcerpt(rows: []))
        XCTAssertNil(KyoChatExcerpt(rows: [row(), row()]))
        XCTAssertNil(KyoChatExcerpt(rows: [row(0), row(2, 0)]))
        XCTAssertNil(KyoChatExcerpt(rows: [row(1, 101, "")]))
        XCTAssertNil(KyoChatExcerpt(rows: [row(1, 101, "   \n\t")]))
        XCTAssertNil(KyoChatExcerpt(rows: [row(1, 101, "bad\u{0000}text")]))
        XCTAssertNil(KyoChatExcerpt(rows: [row(1, 101, "bad\u{202e}text")]))
        XCTAssertNotNil(KyoChatExcerpt(rows: [row(1, 101, "می\u{200c}خواهم 👨‍👩‍👧‍👦")]))
        XCTAssertNil(KyoChatExcerpt(rows: (1...11).map { row(Int32($0)) }))
        let maximum = String(repeating: "ü", count: KyoChatExcerpt.maximumTextBytes / 2)
        XCTAssertNotNil(KyoChatExcerpt(rows: [row(1, 101, maximum)]))
        XCTAssertNil(KyoChatExcerpt(rows: [row(1, 101, maximum), row(2)]))
    }

    func testHTMLNeitherInterpretsMarkupNorFollowsExternalResources() throws {
        let text = "<script>alert(\"x\")</script> & 'x'\n<b>test</b>"
        let excerpt = try XCTUnwrap(KyoChatExcerpt(rows: [row(5, 101, text), row(6, 100, "first")]))
        let html = try XCTUnwrap(String(data: excerpt.html(), encoding: .utf8))
        XCTAssertTrue(html.contains("&lt;script&gt;alert(&quot;x&quot;)&lt;/script&gt; &amp; &#39;x&#39;\n&lt;b&gt;test&lt;/b&gt;"))
        XCTAssertFalse(html.contains("<script>"))
        XCTAssertTrue(html.contains("default-src 'none'"))
        XCTAssertEqual(excerpt.rows.map { $0.id }, [6, 5])
    }

    func testHTMLLocalizesVisibleLabelsAndEscapesThem() throws {
        let excerpt = try XCTUnwrap(KyoChatExcerpt(rows: [
            row(), .init(id: 2, timestamp: 102, isOutgoing: false, text: "hi")
        ]))
        let html = try XCTUnwrap(String(data: excerpt.html(
            languageTag: "ru\" onload=\"x", title: "Переписка <script>", outgoing: "Ваше & личное", incoming: "Входящее"
        ), encoding: .utf8))
        XCTAssertTrue(html.contains("lang=\"ru&quot; onload=&quot;x\""))
        XCTAssertTrue(html.contains("<title>Переписка &lt;script&gt;</title>"))
        XCTAssertTrue(html.contains("Ваше &amp; личное"))
        XCTAssertTrue(html.contains("Входящее"))
        XCTAssertFalse(html.contains("<script>"))
    }

    func testJSONCarriesStableDesktopStyleTextRowsAndNoPeerIdentifiers() throws {
        let text = "hello 👋\nline two"
        let excerpt = try XCTUnwrap(KyoChatExcerpt(rows: [row(3, 104, text), row(2, 104)]))
        let json = try XCTUnwrap(excerpt.json())
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
        let rows = try XCTUnwrap(document["messages"] as? [[String: Any]])
        XCTAssertEqual(rows.compactMap { $0["id"] as? Int }, [1, 2])
        XCTAssertEqual(rows[1]["date_unixtime"] as? String, "104")
        XCTAssertEqual(rows[1]["text"] as? String, text)
        XCTAssertEqual(rows[1]["text_entities"] as? [[String: String]], [["type": "plain", "text": text]])
        XCTAssertNil(rows[1]["from_id"])
        XCTAssertNil(document["id"])
    }
}
