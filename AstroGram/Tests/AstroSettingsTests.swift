import AstroSettings
import Foundation
import XCTest

final class AstroSettingsTests: XCTestCase {
    func testExtendedBackgroundDefaultsOffAndPersists() throws {
        let suite = "AstroGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.extendedBackgroundNotifications)
        settings.extendedBackgroundNotifications = true
        XCTAssertTrue(AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))).extendedBackgroundNotifications)
    }
    func testBackgroundNotificationsDefaultOffAndPersist() throws {
        let suite = "AstroGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.backgroundNotifications)
        settings.backgroundNotifications = true
        XCTAssertTrue(AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))).backgroundNotifications)
        settings.backgroundNotifications = false
        XCTAssertFalse(settings.backgroundNotifications)
    }
    func testFAQShortcutDefaultsToOffAndPersistsBothValues() throws {
        let suite = "AstroGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.showFAQShortcut)

        settings.showFAQShortcut = true
        let reopened = AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertTrue(reopened.showFAQShortcut)

        reopened.showFAQShortcut = false
        XCTAssertFalse(settings.showFAQShortcut)
    }

    func testStartupStorageKeepsSharedModeWhenAppGroupAndKeychainAreAvailable() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        let storage = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { group, _, _ in
                XCTAssertEqual(group, "TEAMID.org.astrogram.tests")
                return .available
            }
        )

        XCTAssertEqual(storage.mode, .shared)
        XCTAssertEqual(storage.baseURL, shared)
        XCTAssertNil(storage.privateKeychainScope)
        XCTAssertFalse(storage.usesPrivateKeychain)
        XCTAssertFalse(storage.standaloneNoticePending)
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGram/.storage-identity").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGramStandalone/telegram-data").path))
    }

    func testSharedStoragePinsTheConfiguredGroupAndFailsClosedWhenItChangesOrDisappears() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared/AstroGram/org.astrogram.tests", isDirectory: true)
        var keychainAvailable = true

        let first = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { group, _, _ in
                XCTAssertEqual(group, "TEAMID.org.astrogram.tests")
                return keychainAvailable ? .available : .missingEntitlement
            }
        )
        XCTAssertEqual(first.mode, .shared)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
        let sentinel = shared.appendingPathComponent("sentinel")
        try Data([1, 2, 3]).write(to: sentinel)

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: root.appendingPathComponent("shared/AstroGram/changed", isDirectory: true),
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .sharedStorageUnavailable)
        }

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.changed",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .sharedStorageUnavailable)
        }

        keychainAvailable = false
        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: nil,
            keychainAccess: { _, _, _ in .missingEntitlement }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .sharedStorageUnavailable)
        }
        XCTAssertEqual(try Data(contentsOf: sentinel), Data([1, 2, 3]))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGramStandalone/telegram-data").path))
    }

    func testStandaloneStoragePersistsIdentityAndDoesNotSwitchBackToShared() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        let scope = UUID().uuidString
        var standaloneIdentityExists = false
        let standalone = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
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

        let restarted = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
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

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .failure(-25308) }
        ))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.path))

        _ = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        )
        try Data("corrupt".utf8).write(to: support.appendingPathComponent("AstroGram/.storage-identity"), options: .atomic)
        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        ))
    }

    func testStandaloneDatabaseWithoutIdentityIsNeverAssignedANewKeychainScope() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let database = support.appendingPathComponent("AstroGramStandalone/telegram-data", isDirectory: true)
        try FileManager.default.createDirectory(at: database, withIntermediateDirectories: true)

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        ))
    }

    func testStandaloneStorageFailsClosedWhenKeychainIdentityDisappears() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let scope = UUID().uuidString
        _ = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available },
            makeScope: { scope }
        )

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .identityMissing }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .keychainIdentityMissing)
        }
    }

}
