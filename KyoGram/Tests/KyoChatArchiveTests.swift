import KyoChatArchive
import Foundation
import XCTest

final class KyoChatArchiveTests: XCTestCase {
    private func archive() throws -> Data {
        return try KyoChatArchive.exportMessage("Надёжный текст 👨‍👩‍👧‍👦", sentAt: Date(timeIntervalSince1970: 0))
    }

    func testOwnZIPRoundTripAndGenericTXT() throws {
        let zip = try self.archive()
        XCTAssertEqual(try KyoChatArchive.importOwnZIP(zip), "KyoGram message export\nSent: 1970-01-01T00:00:00Z\n\nНадёжный текст 👨‍👩‍👧‍👦\n")
        XCTAssertEqual(try KyoChatArchive.importTXT(Data("Other text\r\nПривет".utf8)), "Other text\r\nПривет")
    }

    func testExportSelectionContainsExactlyEntriesInProvidedOrder() throws {
        let selection = [
            KyoChatArchive.MessageText(text: "First selected message", sentAt: Date(timeIntervalSince1970: 0)),
            KyoChatArchive.MessageText(text: "Second selected message", sentAt: Date(timeIntervalSince1970: 61))
        ]
        let zip = try KyoChatArchive.exportMessages(selection)
        XCTAssertEqual(
            try KyoChatArchive.importOwnZIP(zip),
            "KyoGram selected messages export\nSent: 1970-01-01T00:00:00Z\n\nFirst selected message\n\nSent: 1970-01-01T00:01:01Z\n\nSecond selected message\n"
        )
    }

    func testSelectionLimitsRejectTheEntireExport() throws {
        let text = KyoChatArchive.MessageText(text: "X", sentAt: Date(timeIntervalSince1970: 0))
        XCTAssertThrowsError(try KyoChatArchive.exportMessages([]))
        XCTAssertNoThrow(try KyoChatArchive.exportMessages(Array(repeating: text, count: KyoChatArchive.maxSelectedMessages)))
        XCTAssertThrowsError(try KyoChatArchive.exportMessages(Array(repeating: text, count: KyoChatArchive.maxSelectedMessages + 1)))
        let large = KyoChatArchive.MessageText(text: String(repeating: "X", count: KyoChatArchive.maxTextBytes / 2), sentAt: Date(timeIntervalSince1970: 0))
        XCTAssertThrowsError(try KyoChatArchive.exportMessages([large, large]))
        let empty = KyoChatArchive.MessageText(text: " ", sentAt: Date(timeIntervalSince1970: 0))
        XCTAssertThrowsError(try KyoChatArchive.exportMessages([text, empty]))
    }

    func testZIPRejectsUnexpectedEntryNameAndMalformedArchive() throws {
        var changedName = try self.archive()
        changedName.replaceSubrange(30 ..< 33, with: [0x2e, 0x2e, 0x2f])
        XCTAssertThrowsError(try KyoChatArchive.importOwnZIP(changedName))
        XCTAssertThrowsError(try KyoChatArchive.importOwnZIP(Data(changedName.dropLast(10))))
        var trailing = try self.archive()
        trailing.append(0x00)
        XCTAssertThrowsError(try KyoChatArchive.importOwnZIP(trailing))
    }

    func testZIPRejectsUnexpectedCompressionAndIntegrityMismatch() throws {
        var zip = try self.archive()
        zip[8] = 8
        XCTAssertThrowsError(try KyoChatArchive.importOwnZIP(zip))
        var changedPayload = try self.archive()
        changedPayload[60] ^= 0x01
        XCTAssertThrowsError(try KyoChatArchive.importOwnZIP(changedPayload))
    }

    func testLimitsAndInvalidText() throws {
        XCTAssertThrowsError(try KyoChatArchive.importTXT(Data(repeating: 0x61, count: KyoChatArchive.maxTextBytes + 1)))
        XCTAssertThrowsError(try KyoChatArchive.importTXT(Data([0xff])))
        XCTAssertThrowsError(try KyoChatArchive.importTXT(Data([0x61, 0x00])))
        XCTAssertThrowsError(try KyoChatArchive.importTXT(Data("abc\u{202e}def".utf8)))
        XCTAssertThrowsError(try KyoChatArchive.importTXT(Data("abc\u{2066}def\u{2069}".utf8)))
        XCTAssertEqual(try KyoChatArchive.importTXT(Data("می\u{200c}خواهم 👨‍👩‍👧‍👦".utf8)), "می\u{200c}خواهم 👨‍👩‍👧‍👦")
        XCTAssertThrowsError(try KyoChatArchive.exportMessage(" ", sentAt: Date()))
        let zip = try self.archive()
        var oversizedHeader = zip
        oversizedHeader.replaceSubrange(22 ..< 26, with: [0xff, 0xff, 0xff, 0x7f])
        XCTAssertThrowsError(try KyoChatArchive.importOwnZIP(oversizedHeader))
    }
}
