@testable import AstroChatArchive
import Foundation
import XCTest

final class AstroArchiveTemporaryStoreTests: XCTestCase {
    private func withFixture(_ body: (URL, URL) throws -> Void) throws {
        let fm = FileManager.default
        let fixture = fm.temporaryDirectory.appendingPathComponent("AstroArchiveTests-" + UUID().uuidString, isDirectory: true)
        let root = fixture.appendingPathComponent("AstroGram-MessageExports-v1", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: fixture) }
        try body(fixture, root)
    }

    private func exportFixture(in root: URL, marker: Bool = true, archive: Bool = true) throws -> (directory: URL, zip: URL, marker: URL) {
        let name = "export-" + UUID().uuidString
        let directory = root.appendingPathComponent(name, isDirectory: true)
        let archiveURL = directory.appendingPathComponent(AstroChatArchive.zipFilename)
        let markerURL = directory.appendingPathComponent(AstroArchiveTemporaryStore.markerName)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        if marker {
            try AstroArchiveTemporaryStore.markerContents(name).write(to: markerURL)
        }
        if archive {
            try Data("an interrupted temporary copy".utf8).write(to: archiveURL)
        }
        return (directory, archiveURL, markerURL)
    }

    func testReclaimsOnlyMarkedOldArchivesIncludingInterruptedWrites() throws {
        try self.withFixture { parent, root in
            let fm = FileManager.default
            let orphan = try self.exportFixture(in: root)
            let interrupted = try self.exportFixture(in: root, archive: false)
            let unmarked = try self.exportFixture(in: root, marker: false)
            let oldOutsidePool = try self.exportFixture(in: parent)
            let mismatched = try self.exportFixture(in: root)
            try AstroArchiveTemporaryStore.markerContents("export-" + UUID().uuidString).write(to: mismatched.marker)
            let unknown = try self.exportFixture(in: root)
            let kept = unknown.directory.appendingPathComponent("keep-me.txt")
            try Data("unrelated file".utf8).write(to: kept)

            _ = try AstroArchiveTemporaryStore(root: root)
            XCTAssertFalse(fm.fileExists(atPath: orphan.directory.path))
            XCTAssertFalse(fm.fileExists(atPath: interrupted.directory.path))
            for file in [unmarked.zip, oldOutsidePool.zip, mismatched.zip, unknown.zip, kept] {
                XCTAssertTrue(fm.fileExists(atPath: file.path), "Unexpectedly removed \(file.lastPathComponent)")
            }
        }
    }

    func testIgnoresSymlinkedRootDirectoryMarkerAndArchive() throws {
        try self.withFixture { parent, root in
            let fm = FileManager.default
            let outside = try self.exportFixture(in: parent)
            let linkedRoot = parent.appendingPathComponent("linked-root")
            try fm.createSymbolicLink(at: linkedRoot, withDestinationURL: root)
            XCTAssertThrowsError(try AstroArchiveTemporaryStore(root: linkedRoot))

            let linkedDirectory = root.appendingPathComponent(outside.directory.lastPathComponent)
            try fm.createSymbolicLink(at: linkedDirectory, withDestinationURL: outside.directory)

            let markedArchiveSymlink = try self.exportFixture(in: root, archive: false)
            try fm.createSymbolicLink(at: markedArchiveSymlink.zip, withDestinationURL: outside.zip)

            let externalMarker = parent.appendingPathComponent("external-marker")
            let linkedMarker = try self.exportFixture(in: root, marker: false)
            try AstroArchiveTemporaryStore.markerContents(linkedMarker.directory.lastPathComponent).write(to: externalMarker)
            try fm.createSymbolicLink(at: linkedMarker.marker, withDestinationURL: externalMarker)

            _ = try AstroArchiveTemporaryStore(root: root)
            for url in [outside.zip, outside.marker, externalMarker, linkedDirectory, markedArchiveSymlink.zip, markedArchiveSymlink.marker, linkedMarker.zip] {
                XCTAssertTrue(fm.fileExists(atPath: url.path), "Unexpectedly removed \(url.lastPathComponent)")
            }
        }
    }

    func testLeasePreventsCleanupWhileFilesPickerOwnsArchive() throws {
        try self.withFixture { _, root in
            var store: AstroArchiveTemporaryStore? = try AstroArchiveTemporaryStore(root: root)
            let data = try AstroChatArchive.exportMessage("Example", sentAt: Date(timeIntervalSince1970: 0))
            var archive: AstroExportTemporaryFile? = try AstroExportTemporaryFile(data: data, store: XCTUnwrap(store))
            let url = try XCTUnwrap(archive?.url)
            XCTAssertEqual(url.lastPathComponent, AstroChatArchive.zipFilename)
            XCTAssertThrowsError(try AstroArchiveTemporaryStore(root: root))
            XCTAssertEqual(try Data(contentsOf: url), data)
            XCTAssertTrue(try AstroChatArchive.importOwnZIP(Data(contentsOf: url)).contains("Example"))

            // Today's file is retained as long as its picker keeps the owner.
            archive = nil
            XCTAssertFalse(FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path))
            store = nil
            XCTAssertNoThrow(try AstroArchiveTemporaryStore(root: root))
        }
    }

    func testArchiveNameDirectoryIsNeverDeletedRecursively() throws {
        try self.withFixture { _, root in
            let fixture = try self.exportFixture(in: root, archive: false)
            try FileManager.default.createDirectory(at: fixture.zip, withIntermediateDirectories: false)
            let privateFile = fixture.zip.appendingPathComponent("unrelated")
            try Data("keep".utf8).write(to: privateFile)

            _ = try AstroArchiveTemporaryStore(root: root)
            XCTAssertEqual(try Data(contentsOf: privateFile), Data("keep".utf8))
            XCTAssertTrue(FileManager.default.fileExists(atPath: fixture.marker.path))
        }
    }
}
