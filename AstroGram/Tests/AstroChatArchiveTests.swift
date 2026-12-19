import AstroChatArchive
import Foundation
import XCTest

final class AstroChatArchiveTests: XCTestCase {
    private func archive() throws -> Data {
        return try AstroChatArchive.exportMessage("Надёжный текст 👨‍👩‍👧‍👦", sentAt: Date(timeIntervalSince1970: 0))
    }

    func testOwnZIPRoundTripAndGenericTXT() throws {
        let zip = try self.archive()
        XCTAssertEqual(try AstroChatArchive.importOwnZIP(zip), "AstroGram message export\nSent: 1970-01-01T00:00:00Z\n\nНадёжный текст 👨‍👩‍👧‍👦\n")
        XCTAssertEqual(try AstroChatArchive.importTXT(Data("Other text\r\nПривет".utf8)), "Other text\r\nПривет")
    }

    func testZIPRejectsUnexpectedEntryNameAndMalformedArchive() throws {
        var changedName = try self.archive()
        changedName.replaceSubrange(30 ..< 33, with: [0x2e, 0x2e, 0x2f])
        XCTAssertThrowsError(try AstroChatArchive.importOwnZIP(changedName))
        XCTAssertThrowsError(try AstroChatArchive.importOwnZIP(Data(changedName.dropLast(10))))
        var trailing = try self.archive()
        trailing.append(0x00)
        XCTAssertThrowsError(try AstroChatArchive.importOwnZIP(trailing))
    }

    func testZIPRejectsUnexpectedCompressionAndIntegrityMismatch() throws {
        var zip = try self.archive()
        zip[8] = 8
        XCTAssertThrowsError(try AstroChatArchive.importOwnZIP(zip))
        var changedPayload = try self.archive()
        changedPayload[60] ^= 0x01
        XCTAssertThrowsError(try AstroChatArchive.importOwnZIP(changedPayload))
    }

    func testLimitsAndInvalidText() throws {
        XCTAssertThrowsError(try AstroChatArchive.importTXT(Data(repeating: 0x61, count: AstroChatArchive.maxTextBytes + 1)))
        XCTAssertThrowsError(try AstroChatArchive.importTXT(Data([0xff])))
        XCTAssertThrowsError(try AstroChatArchive.importTXT(Data([0x61, 0x00])))
        XCTAssertThrowsError(try AstroChatArchive.exportMessage(" ", sentAt: Date()))
        let zip = try self.archive()
        var oversizedHeader = zip
        oversizedHeader.replaceSubrange(22 ..< 26, with: [0xff, 0xff, 0xff, 0x7f])
        XCTAssertThrowsError(try AstroChatArchive.importOwnZIP(oversizedHeader))
    }
}
