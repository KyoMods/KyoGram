import KyoSettings
import Foundation
import XCTest

final class KyoLocalMessageHistoryTests: XCTestCase {
    private func testStore(_ run: (KyoLocalMessageHistory, URL) throws -> Void) throws {
        let suite = "KyoLocalMessageHistoryTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        try run(KyoLocalMessageHistory(defaults: defaults, directory: directory), directory)
    }

    private func observation(peer: Int64 = 10, id: Int32 = 1, revision: Int32, text: String, global: Bool = false) -> KyoHistoryObservation {
        return KyoHistoryObservation(key: KyoHistoryMessageKey(peerId: peer, messageId: id, usesGlobalId: global), chatTitle: "Example chat", text: text, revision: revision)
    }

    func testDefaultOffAndClearPreventsOldVersionsReturning() throws {
        try self.testStore { store, directory in
            store.observe([self.observation(revision: 1, text: "off")], accountId: 1)
            XCTAssertTrue(store.entries(accountId: 1).isEmpty)
            store.setEnabled(true, accountId: 1)
            store.observe([self.observation(revision: 2, text: "first enabled")], accountId: 1)
            XCTAssertTrue(store.entries(accountId: 1).isEmpty)
            XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
            store.observe([self.observation(revision: 3, text: "new")], accountId: 1)
            XCTAssertEqual(store.entries(accountId: 1).map(\.text), ["first enabled"])
            store.setEnabled(false, accountId: 1)
            XCTAssertTrue(store.entries(accountId: 1).isEmpty)
            XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
            store.setEnabled(true, accountId: 1)
            XCTAssertTrue(store.entries(accountId: 1).isEmpty)
        }
    }

    func testOnlyObservedDeletionsAndCorrectAccountAndPeer() throws {
        try self.testStore { store, _ in
            store.setEnabled(true, accountId: 1)
            store.setEnabled(true, accountId: 2)
            let direct = self.observation(revision: 1, text: "direct", global: true)
            let channel = self.observation(peer: 20, revision: 1, text: "channel")
            store.observe([direct, channel], accountId: 1)
            store.markDeleted(keys: [], globalIds: [1, 1000], accountId: 1)
            store.markDeleted(keys: [direct.key], globalIds: [], accountId: 1)
            XCTAssertEqual(store.entries(accountId: 1).map(\.text), ["direct"])
            XCTAssertEqual(store.entries(accountId: 1).map(\.kind), [.deleted])
            XCTAssertTrue(store.entries(accountId: 2).isEmpty)
            store.markDeleted(keys: [channel.key], globalIds: [], accountId: 1)
            XCTAssertEqual(store.entries(accountId: 1).map(\.text), ["channel", "direct"])
        }
    }

    func testStaleAndNewlyIneligibleSnapshotsDoNotBecomeDeletions() throws {
        try self.testStore { store, _ in
            let now = Date(timeIntervalSince1970: 1_000_000)
            let later = now.addingTimeInterval(8 * 86400)
            store.setEnabled(true, accountId: 1)
            let stale = self.observation(id: 1, revision: 1, text: "stale")
            store.observe([stale], accountId: 1, now: now)
            store.markDeleted(keys: [stale.key], globalIds: [], accountId: 1, now: later)
            XCTAssertTrue(store.entries(accountId: 1, now: later).isEmpty)
            let disallowed = self.observation(id: 2, revision: 1, text: "earlier")
            store.observe([disallowed], accountId: 1, now: later)
            store.observe([self.observation(id: 2, revision: 2, text: "updated")], accountId: 1, now: later)
            XCTAssertEqual(store.entries(accountId: 1, now: later).count, 1)
            store.forgetMessages(keys: [disallowed.key], accountId: 1, now: later)
            store.markDeleted(keys: [disallowed.key], globalIds: [], accountId: 1, now: later)
            XCTAssertTrue(store.entries(accountId: 1, now: later).isEmpty)
        }
    }

    func testPreviousConsentGenerationCannotReadWriteOrEraseAfterReenabling() throws {
        try self.testStore { store, _ in
            store.setEnabled(true, accountId: 1)
            let first = try XCTUnwrap(store.activeGeneration(accountId: 1))
            store.setEnabled(false, accountId: 1)
            store.setEnabled(true, accountId: 1)
            let second = try XCTUnwrap(store.activeGeneration(accountId: 1))
            XCTAssertNotEqual(first, second)
            let firstVersion = self.observation(revision: 1, text: "newly enabled session")
            store.observe([firstVersion], accountId: 1, generation: second)
            store.observe([self.observation(revision: 2, text: "late callback")], accountId: 1, generation: first)
            store.markDeleted(keys: [firstVersion.key], globalIds: [], accountId: 1, generation: first)
            store.forgetChat(peerId: firstVersion.key.peerId, accountId: 1, generation: first)
            XCTAssertTrue(store.entries(accountId: 1, generation: second).isEmpty)
            store.observe([self.observation(revision: 3, text: "still enabled")], accountId: 1, generation: second)
            XCTAssertEqual(store.entries(accountId: 1, generation: second).map(\.text), ["newly enabled session"])
            XCTAssertTrue(store.entries(accountId: 1, generation: first).isEmpty)
        }
    }

    func testOnlyExactRecentlyObservedDeletionGetsExplicitAttribution() throws {
        try self.testStore { store, _ in
            store.setEnabled(true, accountId: 1)
            let generation = try XCTUnwrap(store.activeGeneration(accountId: 1))
            store.setEnabled(true, accountId: 2)
            let own = self.observation(id: 1, revision: 1, text: "own visible")
            let unseen = self.observation(id: 2, revision: 2, text: "unseen")
            let changed = self.observation(id: 1, revision: 1, text: "does not match")
            store.observe([own], accountId: 1, generation: generation)
            XCTAssertEqual(store.deletionObservations(keys: [own.key, unseen.key], accountId: 1, generation: generation), [own])
            store.markDeletedByYou(validated: [unseen, changed], accountId: 1, generation: generation)
            XCTAssertTrue(store.entries(accountId: 1).isEmpty)
            store.markDeletedByYou(validated: [own], accountId: 2, generation: generation)
            XCTAssertTrue(store.entries(accountId: 2).isEmpty)
            store.markDeletedByYou(validated: [own], accountId: 1, generation: generation)
            store.markDeleted(keys: [own.key], globalIds: [], accountId: 1, generation: generation)
            XCTAssertEqual(store.entries(accountId: 1).map(\.kind), [.deletedByYou])
            XCTAssertEqual(store.entries(accountId: 1).map(\.text), [own.text])
            store.setEnabled(false, accountId: 1)
            store.setEnabled(true, accountId: 1)
            store.observe([own], accountId: 1)
            store.markDeletedByYou(validated: [own], accountId: 1, generation: generation)
            XCTAssertTrue(store.entries(accountId: 1).isEmpty)
        }
    }

    func testExpiryAndRemovingNewlyProtectedChat() throws {
        try self.testStore { store, _ in
            let now = Date(timeIntervalSince1970: 1_000_000)
            store.setEnabled(true, accountId: 1)
            store.observe([self.observation(revision: 1, text: "old")], accountId: 1, now: now)
            store.observe([self.observation(revision: 2, text: "new")], accountId: 1, now: now)
            XCTAssertEqual(store.entries(accountId: 1, now: now).map(\.text), ["old"])
            XCTAssertTrue(store.entries(accountId: 1, now: now.addingTimeInterval(8 * 86400)).isEmpty)
            store.observe([self.observation(revision: 3, text: "newer")], accountId: 1, now: now)
            store.forgetChat(peerId: 10, accountId: 1, now: now)
            store.markDeleted(keys: [self.observation(revision: 3, text: "").key], globalIds: [], accountId: 1, now: now)
            XCTAssertTrue(store.entries(accountId: 1, now: now).isEmpty)
        }
    }

    func testDisableSweepsOrphanedGenerationFilesAndRenamedChatStillAttributesOwnDeletion() throws {
        try self.testStore { store, directory in
            let now = Date(timeIntervalSince1970: 2_000_000)
            store.setEnabled(true, accountId: 5)
            let generation = try XCTUnwrap(store.activeGeneration(accountId: 5))
            let orphan = directory.appendingPathComponent("5-\(UUID().uuidString).json")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data("[]".utf8).write(to: orphan)
            let seen = KyoHistoryObservation(key: KyoHistoryMessageKey(peerId: 10, messageId: 42, usesGlobalId: true), chatTitle: "Old Title", text: "mine", revision: 1)
            let renamed = KyoHistoryObservation(key: seen.key, chatTitle: "New Title", text: "mine", revision: 1)
            store.observe([seen], accountId: 5, generation: generation, now: now)
            store.markDeletedByYou(validated: [renamed], accountId: 5, generation: generation, now: now)
            XCTAssertEqual(store.entries(accountId: 5, generation: generation, now: now).map(\.kind), [.deletedByYou])
            store.setEnabled(false, accountId: 5)
            XCTAssertFalse(FileManager.default.fileExists(atPath: orphan.path))
        }
    }
}
