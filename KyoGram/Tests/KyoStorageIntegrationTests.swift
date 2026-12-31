import KyoSettings
import Darwin
import Foundation
import XCTest

final class KyoStorageIntegrationTests: XCTestCase {
    func testSharedMigrationRetainsStandaloneCopyAndPinsSharedIdentity() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("group/app", isDirectory: true)
        let scope = UUID().uuidString
        let old = try KyoStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.test", sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }, makeScope: { scope })
        let database = old.baseURL.appendingPathComponent("telegram-data/database")
        try FileManager.default.createDirectory(at: database.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("session".utf8).write(to: database)
        let legacyMarker = old.baseURL.appendingPathComponent(".storage-identity")
        try Data("standalone-keychain-namespace".utf8).write(to: legacyMarker)
        var migrated = false
        try KyoStartupStorage.migrateStandaloneToShared(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available }, migrateKeychain: { sourceScope, group, sharedScope in
            XCTAssertEqual(sourceScope, scope)
            XCTAssertEqual(group, "group.test")
            XCTAssertNotNil(UUID(uuidString: sharedScope))
            migrated = true
            return { XCTFail("Committed migration must not roll back Keychain") }
        })
        XCTAssertTrue(migrated)
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
        XCTAssertEqual(try Data(contentsOf: shared.appendingPathComponent("telegram-data/database")), Data("session".utf8))
        XCTAssertTrue(FileManager.default.fileExists(atPath: legacyMarker.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.appendingPathComponent(".storage-identity").path))
        let reopened = try KyoStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(reopened.mode, .shared)
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("KyoGram/.storage-identity.standalone").path))
        try KyoStartupStorage.restoreMode(.standalone, applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(try KyoStartupStorage.currentMode(applicationSupportURL: support), .standalone)
        try KyoStartupStorage.restoreMode(.shared, applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(try KyoStartupStorage.currentMode(applicationSupportURL: support), .shared)
        XCTAssertThrowsError(try KyoStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .identityMissing }))
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
    }

    func testSharedMigrationFailureKeepsStandaloneIdentityAndDatabase() throws {
        enum Failure: Error { case keychain }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("group/app", isDirectory: true)
        let scope = UUID().uuidString
        let old = try KyoStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.test", sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }, makeScope: { scope })
        let database = old.baseURL.appendingPathComponent("telegram-data/database")
        try FileManager.default.createDirectory(at: database.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("session".utf8).write(to: database)
        XCTAssertThrowsError(try KyoStartupStorage.migrateStandaloneToShared(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available }, migrateKeychain: { _, _, _ in throw Failure.keychain }))
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.path))
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
        let reopened = try KyoStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(reopened.mode, .standalone)
    }
    func testStorageCopyPreservesSourceAndRefusesExistingDestination() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source", isDirectory: true)
        let destination = root.appendingPathComponent("shared/data", isDirectory: true)
        try FileManager.default.createDirectory(at: source.appendingPathComponent("nested"), withIntermediateDirectories: true)
        let payload = Data("account state".utf8)
        try payload.write(to: source.appendingPathComponent("nested/database"))
        try kyoCopyStorage(source: source, destination: destination)
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("nested/database")), payload)
        XCTAssertEqual(try Data(contentsOf: source.appendingPathComponent("nested/database")), payload)
        XCTAssertThrowsError(try kyoCopyStorage(source: source, destination: destination)) { error in
            XCTAssertEqual(error as? KyoStorageCopyError, .destinationExists)
        }
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("nested/database")), payload)
    }

    func testStorageCopyVerifiesFilesAcrossMultipleChunks() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source")
        let destination = root.appendingPathComponent("destination")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        let payload = Data(repeating: 0x5a, count: 3 * 1024 * 1024 + 17)
        try payload.write(to: source.appendingPathComponent("database"))
        try kyoCopyStorage(source: source, destination: destination)
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("database")), payload)
        XCTAssertEqual(try Data(contentsOf: source.appendingPathComponent("database")), payload)
    }

    func testStorageCopySkipsOnlyBroadcastNamedPipes() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source")
        let broadcast = source.appendingPathComponent("telegram-data/broadcast-coordination")
        let destination = root.appendingPathComponent("destination")
        try FileManager.default.createDirectory(at: broadcast, withIntermediateDirectories: true)
        let pipe = broadcast.appendingPathComponent("0-audio-123")
        XCTAssertEqual(mkfifo(pipe.path, 0o600), 0)
        try Data("keep".utf8).write(to: broadcast.appendingPathComponent("ordinary"))
        try kyoCopyStorage(source: source, destination: destination)
        XCTAssertTrue(FileManager.default.fileExists(atPath: pipe.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.appendingPathComponent("telegram-data/broadcast-coordination/0-audio-123").path))
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("telegram-data/broadcast-coordination/ordinary")), Data("keep".utf8))
        XCTAssertEqual(mkfifo(source.appendingPathComponent("unexpected-pipe").path, 0o600), 0)
        let secondDestination = root.appendingPathComponent("second-destination")
        XCTAssertThrowsError(try kyoCopyStorage(source: source, destination: secondDestination))
        XCTAssertFalse(FileManager.default.fileExists(atPath: secondDestination.path))
    }

    func testStorageCopyRejectsSymbolicLinksWithoutPublishingDestination() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source", isDirectory: true)
        let destination = root.appendingPathComponent("shared/data", isDirectory: true)
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: source.appendingPathComponent("link"), withDestinationURL: root)
        XCTAssertThrowsError(try kyoCopyStorage(source: source, destination: destination))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
    }

    func testStartupStorageKeepsSharedModeWhenAppGroupAndKeychainAreAvailable() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        let storage = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { group, _, _ in
                XCTAssertEqual(group, "TEAMID.org.kyogram.tests")
                return .available
            }
        )

        XCTAssertEqual(storage.mode, .shared)
        XCTAssertEqual(storage.baseURL, shared)
        XCTAssertNil(storage.privateKeychainScope)
        XCTAssertFalse(storage.usesPrivateKeychain)
        XCTAssertFalse(storage.standaloneNoticePending)
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("KyoGram/.storage-identity").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("KyoGramStandalone/telegram-data").path))
    }

    func testSharedStoragePinsTheConfiguredGroupAndFailsClosedWhenItChangesOrDisappears() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared/KyoGram/org.kyogram.tests", isDirectory: true)
        var keychainAvailable = true

        let first = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { group, _, _ in
                XCTAssertEqual(group, "TEAMID.org.kyogram.tests")
                return keychainAvailable ? .available : .missingEntitlement
            }
        )
        XCTAssertEqual(first.mode, .shared)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
        let sentinel = shared.appendingPathComponent("sentinel")
        try Data([1, 2, 3]).write(to: sentinel)

        let reopenedSame = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .available }
        )
        XCTAssertEqual(reopenedSame.mode, .shared)
        XCTAssertEqual(reopenedSame.baseURL, shared)

        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: root.appendingPathComponent("shared/KyoGram/changed", isDirectory: true),
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? KyoStartupStorageError, .sharedStorageUnavailable)
        }

        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.changed",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? KyoStartupStorageError, .sharedStorageUnavailable)
        }

        keychainAvailable = false
        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: nil,
            keychainAccess: { _, _, _ in .missingEntitlement }
        )) { error in
            XCTAssertEqual(error as? KyoStartupStorageError, .sharedStorageUnavailable)
        }
        XCTAssertEqual(try Data(contentsOf: sentinel), Data([1, 2, 3]))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("KyoGramStandalone/telegram-data").path))
    }

    func testSharedReopenAfterUnlockRequiresOriginalContainerAndDoesNotMutateData() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let identity = support.appendingPathComponent("KyoGram/.storage-identity")
        let database = shared.appendingPathComponent("telegram-data", isDirectory: true)
        try fm.createDirectory(at: database, withIntermediateDirectories: true)
        let sentinel = database.appendingPathComponent("sentinel")
        let bytes = Data("existing data".utf8)
        try bytes.write(to: sentinel)

        let group = "group.example.tests"
        let accessGroup = "TEST.example.tests"
        _ = try KyoStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: group,
            sharedKeychainAccessGroup: accessGroup, keychainAccess: { _, _, _ in .available }
        )
        let originalIdentity = try Data(contentsOf: identity)
        var probes = 0
        var probeResult = KyoKeychainAccess.failure(-25308)
        func reopen(_ container: URL?, groupIdentifier: String, keychainGroup: String?) throws -> KyoStartupStorage {
            return try KyoStartupStorage.resolve(
                applicationSupportURL: support, sharedContainerURL: container, groupIdentifier: groupIdentifier,
                sharedKeychainAccessGroup: keychainGroup, keychainAccess: { checkedGroup, scope, create in
                    probes += 1
                    XCTAssertEqual(checkedGroup, accessGroup)
                    XCTAssertNil(scope)
                    XCTAssertFalse(create)
                    return probeResult
                }, requiredExistingMode: .shared, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
            )
        }

        let otherContainer = root.appendingPathComponent("other", isDirectory: true)
        for (container, groupID, keychainGroup) in [
            (nil as URL?, group, accessGroup as String?), (otherContainer, group, accessGroup),
            (shared, "group.example.other", accessGroup), (shared, group, nil)
        ] {
            XCTAssertThrowsError(try reopen(container, groupIdentifier: groupID, keychainGroup: keychainGroup)) {
                XCTAssertEqual($0 as? KyoStartupStorageError, .sharedStorageUnavailable)
            }
        }
        XCTAssertEqual(probes, 0)
        let failures: [(KyoKeychainAccess, KyoStartupStorageError)] = [
            // A second unlock/foreground signal while still locked must not open another store.
            (.failure(-25308), .keychain(-25308)), (.failure(-25308), .keychain(-25308)),
            (.failure(-25291), .keychain(-25291)),
            (.missingEntitlement, .sharedStorageUnavailable), (.identityMissing, .sharedStorageUnavailable)
        ]
        for (result, expected) in failures {
            probeResult = result
            XCTAssertThrowsError(try reopen(shared, groupIdentifier: group, keychainGroup: accessGroup)) {
                XCTAssertEqual($0 as? KyoStartupStorageError, expected)
            }
        }
        probeResult = .available
        let recovered = try reopen(shared, groupIdentifier: group, keychainGroup: accessGroup)
        XCTAssertEqual(probes, failures.count + 1)
        XCTAssertEqual(recovered.mode, .shared)
        XCTAssertEqual(recovered.baseURL, shared)
        XCTAssertFalse(recovered.usesPrivateKeychain)
        XCTAssertEqual(try Data(contentsOf: identity), originalIdentity)
        XCTAssertEqual(try Data(contentsOf: sentinel), bytes)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: support.path), ["KyoGram"])
        XCTAssertFalse(fm.fileExists(atPath: otherContainer.path))
    }

    func testSharedReopenNeverCreatesStorageWhenIdentityIsNotVisible() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        try fm.createDirectory(at: shared, withIntermediateDirectories: true)
        let marker = shared.appendingPathComponent("sentinel")
        let bytes = Data("existing shared store".utf8)
        try bytes.write(to: marker)
        for container in [nil, shared] {
            XCTAssertThrowsError(try KyoStartupStorage.resolve(
                applicationSupportURL: support, sharedContainerURL: container, groupIdentifier: "group.example.tests",
                sharedKeychainAccessGroup: "TEST.example.tests",
                keychainAccess: { _, _, _ in XCTFail("Retry probed without an identity"); return .available },
                requiredExistingMode: .shared, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
            )) {
                XCTAssertEqual($0 as? KyoStartupStorageError, .sharedStorageUnavailable)
            }
            XCTAssertFalse(fm.fileExists(atPath: support.path))
            XCTAssertEqual(try Data(contentsOf: marker), bytes)
        }
    }

    func testSharedReopenNeverSwitchesAStandaloneIdentity() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let existing = try KyoStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.example.tests",
            sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }
        )
        let marker = existing.baseURL.appendingPathComponent("sentinel")
        let bytes = Data("standalone data".utf8)
        try bytes.write(to: marker)
        let identity = support.appendingPathComponent("KyoGram/.storage-identity")
        let originalIdentity = try Data(contentsOf: identity)
        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.example.tests",
            sharedKeychainAccessGroup: "TEST.example.tests",
            keychainAccess: { _, _, _ in XCTFail("Shared retry probed a standalone identity"); return .available },
            requiredExistingMode: .shared, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
        )) {
            XCTAssertEqual($0 as? KyoStartupStorageError, .sharedStorageUnavailable)
        }
        XCTAssertEqual(try Data(contentsOf: identity), originalIdentity)
        XCTAssertEqual(try Data(contentsOf: marker), bytes)
        XCTAssertFalse(fm.fileExists(atPath: shared.path))

        var checked = 0
        let recovered = try KyoStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.example.tests",
            sharedKeychainAccessGroup: "TEST.example.tests", keychainAccess: { group, scope, create in
                checked += 1
                XCTAssertNil(group)
                XCTAssertNotNil(scope)
                XCTAssertEqual(scope, existing.privateKeychainScope)
                XCTAssertFalse(create)
                return .available
            }, requiredExistingMode: .standalone, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
        )
        XCTAssertEqual(checked, 1)
        XCTAssertEqual(recovered.mode, .standalone)
        XCTAssertEqual(recovered.baseURL, existing.baseURL)
        XCTAssertEqual(try Data(contentsOf: identity), originalIdentity)
        XCTAssertEqual(try Data(contentsOf: marker), bytes)
        XCTAssertFalse(fm.fileExists(atPath: shared.path))
    }

    func testStandaloneStoragePersistsIdentityAndDoesNotSwitchBackToShared() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        let scope = UUID().uuidString
        var standaloneIdentityExists = false
        let standalone = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { group, scope, create in
                if group != nil { return .missingEntitlement }
                guard scope != nil else { return .available }
                if create {
                    standaloneIdentityExists = true
                    return .available
                }
                return standaloneIdentityExists ? .available : .identityMissing
            },
            makeScope: { scope }
        )
        XCTAssertEqual(standalone.mode, .standalone)
        XCTAssertEqual(standalone.privateKeychainScope, scope)
        XCTAssertTrue(standalone.standaloneNoticePending)
        XCTAssertTrue(standalone.usesPrivateKeychain)

        let database = standalone.baseURL.appendingPathComponent("telegram-data", isDirectory: true)
        try FileManager.default.createDirectory(at: database, withIntermediateDirectories: true)
        let sentinel = database.appendingPathComponent("sentinel")
        try Data([1, 2, 3]).write(to: sentinel)
        try standalone.acknowledgeStandaloneNotice()

        let restarted = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, scope, _ in scope == nil || standaloneIdentityExists ? .available : .identityMissing }
        )
        XCTAssertEqual(restarted.mode, .standalone)
        XCTAssertEqual(restarted.baseURL, standalone.baseURL)
        XCTAssertEqual(restarted.privateKeychainScope, scope)
        XCTAssertFalse(restarted.standaloneNoticePending)
        XCTAssertEqual(try Data(contentsOf: sentinel), Data([1, 2, 3]))
    }

    func testStartupStorageFailsClosedForTransientKeychainErrorsAndCorruptIdentity() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .failure(-25308) }
        ))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.path))

        _ = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .available }
        )
        try Data("corrupt".utf8).write(to: support.appendingPathComponent("KyoGram/.storage-identity"), options: .atomic)
        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .available }
        ))
    }

    func testStandaloneDatabaseWithoutIdentityIsNeverAssignedANewKeychainScope() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let database = support.appendingPathComponent("KyoGramStandalone/telegram-data", isDirectory: true)
        try FileManager.default.createDirectory(at: database, withIntermediateDirectories: true)

        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .available }
        ))
    }

    func testStandaloneStorageFailsClosedWhenKeychainIdentityDisappears() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let scope = UUID().uuidString
        _ = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .available },
            makeScope: { scope }
        )

        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.kyogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.kyogram.tests",
            keychainAccess: { _, _, _ in .identityMissing }
        )) { error in
            XCTAssertEqual(error as? KyoStartupStorageError, .keychainIdentityMissing)
        }
    }

    func testRestoreModeReadsLegacyStandaloneIdentityAndRejectsSharedWithoutPath() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let legacyDir = support.appendingPathComponent("KyoGramStandalone", isDirectory: true)
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyDir.appendingPathComponent("telegram-data"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: shared.appendingPathComponent("telegram-data"), withIntermediateDirectories: true)
        let identityDir = support.appendingPathComponent("KyoGram", isDirectory: true)
        try FileManager.default.createDirectory(at: identityDir, withIntermediateDirectories: true)
        let legacyPlist: [String: Any] = ["scope": UUID().uuidString, "noticeAcknowledged": true, "mode": ["standalone": [String: String]()]]
        try PropertyListSerialization.data(fromPropertyList: legacyPlist, format: .binary, options: 0).write(to: legacyDir.appendingPathComponent(".storage-identity"))
        let sharedPlist: [String: Any] = ["noticeAcknowledged": true, "mode": ["shared": [String: String]()], "groupIdentifier": "group.test", "sharedContainerPath": shared.standardizedFileURL.path]
        try PropertyListSerialization.data(fromPropertyList: sharedPlist, format: .binary, options: 0).write(to: identityDir.appendingPathComponent(".storage-identity.shared"))
        try KyoStartupStorage.restoreMode(.shared, applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(try KyoStartupStorage.currentMode(applicationSupportURL: support), .shared)
        let missingPathPlist: [String: Any] = ["noticeAcknowledged": true, "mode": ["shared": [String: String]()], "groupIdentifier": "group.test"]
        try PropertyListSerialization.data(fromPropertyList: missingPathPlist, format: .binary, options: 0).write(to: identityDir.appendingPathComponent(".storage-identity"))
        XCTAssertThrowsError(try KyoStartupStorage.currentMode(applicationSupportURL: support)) { error in
            XCTAssertEqual(error as? KyoStartupStorageError, .invalidIdentity)
        }
    }

    func testSharedStorageReopensAcrossDarwinPrivateVarPrefixAndLegacyIdentity() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }

        let group = "group.700821a1e3ac3b98.1"
        let privateURL = URL(fileURLWithPath: "/private/var/mobile/Containers/Shared/AppGroup/5D34268B-F155-48F6-9B3D-118F375E53B3/KyoGram/app.kyogram.ios", isDirectory: true)
        let symlinkURL = URL(fileURLWithPath: "/var/mobile/Containers/Shared/AppGroup/5D34268B-F155-48F6-9B3D-118F375E53B3/KyoGram/app.kyogram.ios", isDirectory: true)

        // Fresh launch before the subdirectory exists on disk, followed by restarts after iOS strips /private.
        let freshSupport = root.appendingPathComponent("fresh-support", isDirectory: true)
        let first = try KyoStartupStorage.resolve(
            applicationSupportURL: freshSupport,
            sharedContainerURL: privateURL,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        )
        XCTAssertEqual(first.mode, .shared)

        for candidate in [symlinkURL, privateURL, symlinkURL] {
            let reopened = try KyoStartupStorage.resolve(
                applicationSupportURL: freshSupport,
                sharedContainerURL: candidate,
                groupIdentifier: group,
                sharedKeychainAccessGroup: group,
                keychainAccess: { _, _, _ in .available }
            )
            XCTAssertEqual(reopened.mode, .shared)
            XCTAssertEqual(reopened.baseURL, candidate)
        }

        // Genuine container UUID, bundle subpath, or group changes must still fail closed.
        let otherContainer = URL(fileURLWithPath: "/var/mobile/Containers/Shared/AppGroup/11111111-2222-3333-4444-555555555555/KyoGram/app.kyogram.ios", isDirectory: true)
        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: freshSupport,
            sharedContainerURL: otherContainer,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? KyoStartupStorageError, .sharedStorageUnavailable)
        }
        XCTAssertThrowsError(try KyoStartupStorage.resolve(
            applicationSupportURL: freshSupport,
            sharedContainerURL: symlinkURL,
            groupIdentifier: "group.app.kyogram.ios",
            sharedKeychainAccessGroup: "TEAMID.app.kyogram.ios",
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? KyoStartupStorageError, .sharedStorageUnavailable)
        }

        // Existing installations that already wrote "/private/var/..." into .storage-identity must recover cleanly.
        let legacySupport = root.appendingPathComponent("legacy-support", isDirectory: true)
        let identityDir = legacySupport.appendingPathComponent("KyoGram", isDirectory: true)
        try fm.createDirectory(at: identityDir, withIntermediateDirectories: true)
        let legacyPlist: [String: Any] = [
            "noticeAcknowledged": true,
            "mode": ["shared": [String: String]()],
            "groupIdentifier": group,
            "sharedContainerPath": privateURL.path
        ]
        try PropertyListSerialization.data(fromPropertyList: legacyPlist, format: .binary, options: 0)
            .write(to: identityDir.appendingPathComponent(".storage-identity"))

        let recoveredFromSymlink = try KyoStartupStorage.resolve(
            applicationSupportURL: legacySupport,
            sharedContainerURL: symlinkURL,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        )
        XCTAssertEqual(recoveredFromSymlink.mode, .shared)

        let recoveredFromPrivate = try KyoStartupStorage.resolve(
            applicationSupportURL: legacySupport,
            sharedContainerURL: privateURL,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        )
        XCTAssertEqual(recoveredFromPrivate.mode, .shared)

        // restoreMode(.shared) must also tolerate a legacy "/private/..." path vs standardized path.
        let restoreSupport = root.appendingPathComponent("restore-support", isDirectory: true)
        let restoreIdentityDir = restoreSupport.appendingPathComponent("KyoGram", isDirectory: true)
        let restoreShared = root.appendingPathComponent("shared-restore", isDirectory: true)
        try fm.createDirectory(at: restoreShared.appendingPathComponent("telegram-data"), withIntermediateDirectories: true)
        _ = try KyoStartupStorage.resolve(
            applicationSupportURL: restoreSupport,
            sharedContainerURL: nil,
            groupIdentifier: group,
            sharedKeychainAccessGroup: nil,
            keychainAccess: { _, _, _ in .available }
        )
        let standardizedRestorePath = restoreShared.standardized.path
        let alternateStoredPath: String
        if standardizedRestorePath.hasPrefix("/private/var/") || standardizedRestorePath.hasPrefix("/private/tmp/") || standardizedRestorePath.hasPrefix("/private/etc/") {
            alternateStoredPath = String(standardizedRestorePath.dropFirst("/private".count))
        } else if standardizedRestorePath.hasPrefix("/var/") || standardizedRestorePath.hasPrefix("/tmp/") || standardizedRestorePath.hasPrefix("/etc/") {
            alternateStoredPath = "/private" + standardizedRestorePath
        } else {
            alternateStoredPath = standardizedRestorePath + "/"
        }
        let backupSharedPlist: [String: Any] = [
            "noticeAcknowledged": true,
            "mode": ["shared": [String: String]()],
            "groupIdentifier": group,
            "sharedContainerPath": alternateStoredPath
        ]
        try PropertyListSerialization.data(fromPropertyList: backupSharedPlist, format: .binary, options: 0)
            .write(to: restoreIdentityDir.appendingPathComponent(".storage-identity.shared"))
        try KyoStartupStorage.restoreMode(
            .shared,
            applicationSupportURL: restoreSupport,
            sharedContainerURL: restoreShared,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        )
        XCTAssertEqual(try KyoStartupStorage.currentMode(applicationSupportURL: restoreSupport), .shared)
    }

    func testSharedStorageDiagnosticSummaryReportsExactFailureCause() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared/KyoGram/app.kyogram.ios", isDirectory: true)
        let group = "group.700821a1e3ac3b98.1"

        let missingSummary = KyoStartupStorage.sharedStorageDiagnosticSummary(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available },
            requiredExistingMode: .shared
        )
        XCTAssertTrue(missingSummary.contains("reason=identityMissing"))

        _ = try KyoStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        )

        XCTAssertTrue(KyoStartupStorage.sharedStorageDiagnosticSummary(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.app.kyogram.ios",
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        ).contains("reason=groupMismatch"))

        XCTAssertTrue(KyoStartupStorage.sharedStorageDiagnosticSummary(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        ).contains("reason=containerUnavailable"))

        XCTAssertTrue(KyoStartupStorage.sharedStorageDiagnosticSummary(
            applicationSupportURL: support,
            sharedContainerURL: root.appendingPathComponent("other/KyoGram/app.kyogram.ios", isDirectory: true),
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .available }
        ).contains("reason=containerPathMismatch"))

        XCTAssertTrue(KyoStartupStorage.sharedStorageDiagnosticSummary(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: group,
            sharedKeychainAccessGroup: nil,
            keychainAccess: { _, _, _ in .available }
        ).contains("reason=keychainAccessGroupUnavailable"))

        XCTAssertTrue(KyoStartupStorage.sharedStorageDiagnosticSummary(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .missingEntitlement }
        ).contains("reason=keychainMissingEntitlement"))

        let lockedSummary = KyoStartupStorage.sharedStorageDiagnosticSummary(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: group,
            sharedKeychainAccessGroup: group,
            keychainAccess: { _, _, _ in .failure(-25308) }
        )
        XCTAssertTrue(lockedSummary.contains("reason=keychainFailure"))
        XCTAssertTrue(lockedSummary.contains("status=-25308"))
    }

}
