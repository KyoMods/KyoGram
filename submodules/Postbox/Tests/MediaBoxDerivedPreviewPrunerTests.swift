import Foundation
@testable import Postbox
import XCTest

final class MediaBoxDerivedPreviewPrunerTests: XCTestCase {
    func testOnlySelectedSafeDerivedPreviewsAreRemoved() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("AstroPreviewFixture-\(UUID().uuidString)")
        let cache = base.appendingPathComponent("cache")
        try fm.createDirectory(at: cache, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        let old = Date(timeIntervalSince1970: 1_000)
        let cutoff = Date(timeIntervalSince1970: 2_000)
        let fresh = Date(timeIntervalSince1970: 3_000)
        func write(_ parent: URL, _ name: String, _ date: Date = old) throws -> URL {
                let url = parent.appendingPathComponent(name)
                try Data("fixture".utf8).write(to: url)
                try fm.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
                return url
        }
        let source = try write(base, "telegram-cloud-document-2-42")
        let derived = try write(cache, "telegram-cloud-document-2-42:first-frame")
        let freshFrame = try write(cache, "telegram-cloud-document-2-42:scaled-frame-160x90", fresh)
        let held = try write(cache, "telegram-cloud-document-2-42:prefix-first-frame")
        let sticker = try write(cache, "telegram-cloud-document-2-42:animated-sticker-first-frame-160x160-v1")
        let noSource = try write(cache, "telegram-cloud-document-2-44:first-frame")
        let draft = try write(cache, "telegram-local-file-8:first-frame")
        let secret = try write(cache, "secret-file-3-4:first-frame")
        let partial = try write(cache, "telegram-cloud-document-2-42_partial:first-frame")
        let link = cache.appendingPathComponent("telegram-cloud-document-2-42:scaled-frame-1x2")
        try fm.createSymbolicLink(at: link, withDestinationURL: source)
        var removedNames: [String] = []
        let removed = MediaBoxDerivedPreviewPruner.prune(basePath: base.path, categories: [.videoFirstFrames], olderThan: cutoff, maxFiles: 10, cancellation: MediaBoxPreviewPruneCancellation(), canRemove: { _, kind in kind != "prefix-first-frame" }, didRemove: { removedNames.append($0) })
        XCTAssertEqual(removed, 1)
        XCTAssertEqual(removedNames, [derived.lastPathComponent])
        XCTAssertFalse(fm.fileExists(atPath: derived.path))
        for url in [source, freshFrame, held, sticker, noSource, draft, secret, partial, link] { precondition(fm.fileExists(atPath: url.path), url.lastPathComponent) }
        let cancellation = MediaBoxPreviewPruneCancellation()
        let cancelled = MediaBoxDerivedPreviewPruner.prune(basePath: base.path, categories: [.stickerFirstFrames], olderThan: cutoff, maxFiles: 10, cancellation: cancellation, canRemove: { _, _ in
            cancellation.cancel() // Race at the last validation before the file commit.
            return true
        }, didRemove: { _ in XCTFail("No index update for a cancelled deletion") })
        XCTAssertEqual(cancelled, 0)
        XCTAssertTrue(fm.fileExists(atPath: sticker.path))
        let selected = MediaBoxDerivedPreviewPruner.prune(basePath: base.path, categories: [.stickerFirstFrames], olderThan: cutoff, maxFiles: 1, cancellation: MediaBoxPreviewPruneCancellation(), canRemove: { _, _ in true }, didRemove: { removedNames.append($0) })
        XCTAssertEqual(selected, 1)
        XCTAssertEqual(removedNames.last, sticker.lastPathComponent)
        XCTAssertFalse(fm.fileExists(atPath: sticker.path))
        XCTAssertTrue(fm.fileExists(atPath: source.path))
    }
}
