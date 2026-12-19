import AstroSettings
import Foundation
import Darwin
import XCTest

final class AstroSettingsTests: XCTestCase {
    func testRoundCameraChoiceIsSingleUseAndCanBeCancelled() {
        var selection = AstroRoundCameraSelection()
        XCTAssertNil(selection.consume(configuredFront: nil))
        selection.select(front: false)
        XCTAssertEqual(selection.consume(configuredFront: nil), false)
        XCTAssertNil(selection.consume(configuredFront: nil))
        selection.select(front: true)
        selection.clear()
        XCTAssertNil(selection.consume(configuredFront: nil))
        selection.select(front: false)
        XCTAssertEqual(selection.consume(configuredFront: true), true)
        XCTAssertNil(selection.consume(configuredFront: nil))
    }

    func testRoundZoomSliderClampsInvalidAndOutOfRangeValues() {
        XCTAssertEqual(AstroRoundZoom.clamp(-2.0), 1.0)
        XCTAssertEqual(AstroRoundZoom.clamp(2.75), 2.75)
        XCTAssertEqual(AstroRoundZoom.clamp(5.0), 4.0)
        XCTAssertEqual(AstroRoundZoom.clamp(.nan), 1.0)
    }

    func testTranscriptFormattingOnlyChangesCompletedDisplayWhitespace() {
        let input = "Hello! Next sentence. Dr. Example sent https://example.com at 3.14."
        let expected = "Hello!\nNext sentence.\nDr. Example sent https://example.com at 3.14."
        XCTAssertEqual(AstroTranscriptFormatting.displayText(input, enabled: true, isPending: false), expected)
        XCTAssertEqual(AstroTranscriptFormatting.displayText(input, enabled: true, isPending: true), input)
        XCTAssertEqual(AstroTranscriptFormatting.displayText(input, enabled: false, isPending: false), input)
        XCTAssertEqual(AstroTranscriptFormatting.displayText("Привет! Как дела?", enabled: true, isPending: false), "Привет!\nКак дела?")
        XCTAssertEqual(AstroTranscriptFormatting.displayText("你好。再见！", enabled: true, isPending: false), "你好。\n再见！")
        XCTAssertEqual(AstroTranscriptFormatting.displayText("はい。次です。", enabled: true, isPending: false), "はい。\n次です。")
    }

    func testRoundImportTrimAndCrop() {
        XCTAssertNil(AstroRoundImportGeometry.trim(start: 0, end: 100, duration: .infinity, changingStart: true))
        XCTAssertEqual(AstroRoundImportGeometry.trim(start: 12, end: 100, duration: 130, changingStart: true), 12.0 ..< 72.0)
        XCTAssertEqual(AstroRoundImportGeometry.trim(start: 119, end: 100, duration: 120, changingStart: false), 99.75 ..< 100.0)
        XCTAssertEqual(AstroRoundImportGeometry.trim(start: 0, end: 128, duration: 120, changingStart: false), 60.0 ..< 120.0)
        XCTAssertEqual(AstroRoundImportGeometry.filledFrame(source: CGSize(width: 1920, height: 1080), side: 540, x: 1, y: 0), CGRect(x: -420, y: 0, width: 960, height: 540))
        XCTAssertEqual(AstroRoundImportGeometry.filledFrame(source: CGSize(width: 1080, height: 1920), side: 540, x: 0, y: -1), CGRect(x: 0, y: 0, width: 540, height: 960))
    }

    func testRoundStudioPaddingKeepsVideoInTheCanvas() {
        XCTAssertEqual(AstroRoundImportGeometry.innerFrame(side: 400, padding: 0.1), CGRect(x: 40, y: 40, width: 320, height: 320))
        XCTAssertEqual(AstroRoundImportGeometry.innerFrame(side: 400, padding: 0.9), CGRect(x: 80, y: 80, width: 240, height: 240))
        XCTAssertEqual(AstroRoundImportGeometry.innerFrame(side: 400, padding: .nan), CGRect(x: 0, y: 0, width: 400, height: 400))
    }

    func testFullScreenMusicUsesAvailableListAndPersists() throws {
        XCTAssertEqual(AstroMusicPlayerLayout.listTopInset(availableHeight: 500.0, fullScreen: false), 283.0)
        XCTAssertEqual(AstroMusicPlayerLayout.listTopInset(availableHeight: 500.0, fullScreen: true), 0.0)
        XCTAssertEqual(AstroMusicPlayerLayout.listTopInset(availableHeight: 150.0, fullScreen: false), 0.0)
        let suite = "AstroMusicPlayerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).fullScreenMusicPlayer)
        AstroMediaSettings(defaults: defaults).fullScreenMusicPlayer = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).fullScreenMusicPlayer)
    }

    func testSentPhotoSettingsRespectStockProtectionAndHD() throws {
        XCTAssertNil(AstroPhotoSendEncoding.resolve(size: .standard, quality: .standard, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertNil(AstroPhotoSendEncoding.resolve(size: .compact, quality: .compact, forceHD: true, isOrdinaryPhoto: true))
        XCTAssertNil(AstroPhotoSendEncoding.resolve(size: .detail, quality: .detail, forceHD: false, isOrdinaryPhoto: false))
        let sizeOnly = try XCTUnwrap(AstroPhotoSendEncoding.resolve(size: .compact, quality: .standard, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertEqual(sizeOnly.maximumSide, 960)
        XCTAssertNil(sizeOnly.jpegPercentage)
        let qualityOnly = try XCTUnwrap(AstroPhotoSendEncoding.resolve(size: .standard, quality: .detail, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertNil(qualityOnly.maximumSide)
        XCTAssertEqual(qualityOnly.jpegPercentage, 84)
        let suite = "AstroPhotoSendTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoSize, .standard)
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoQuality, .standard)
        AstroMediaSettings(defaults: defaults).outgoingPhotoSize = .detail
        AstroMediaSettings(defaults: defaults).outgoingPhotoQuality = .compact
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoSize.maximumSide, 2048)
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoQuality.jpegPercentage, 48)
    }

    func testSentPhotoKeepsThinPanoramaAndNeverEnlarges() {
        XCTAssertEqual(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 1100, height: 1), maximumSide: 960), CGSize(width: 960, height: 1))
        XCTAssertEqual(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 1, height: 1100), maximumSide: 960), CGSize(width: 1, height: 960))
        XCTAssertEqual(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 12, height: 6), maximumSide: 960), CGSize(width: 12, height: 6))
        XCTAssertNil(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 0, height: 6), maximumSide: 960))
    }

    func testOfflineVoiceQueueStartsAtAnchorAndBoundsUniqueNewerItems() throws {
        XCTAssertEqual(AstroOfflineQueueSelection.newer([42, 12, 31, 31, 51, 35, 20], than: 20, maximum: 3), [31, 35, 42])
        XCTAssertEqual(AstroOfflineQueueSelection.newer([5, 6], than: 6, maximum: 60), [])
        XCTAssertEqual(AstroOfflineQueueSelection.newer([5, 6], than: 2, maximum: 0), [])
        XCTAssertTrue(AstroOfflineQueueSelection.authorization(previous: nil, current: true))
        XCTAssertFalse(AstroOfflineQueueSelection.authorization(previous: true, current: false))
        XCTAssertFalse(AstroOfflineQueueSelection.authorization(previous: false, current: true))
        let suite = "AstroOfflineVoiceQueueTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).offlineVoiceQueue)
        AstroMediaSettings(defaults: defaults).offlineVoiceQueue = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).offlineVoiceQueue)
    }

    func testBottomVideoControlsReserveFooterAndFallBackOnShortScreens() {
        XCTAssertEqual(AstroVideoControlsPlacement.verticalOffset(container: 800, controls: 60, top: 50, reservedBottom: 170, preferBottom: true), 570)
        XCTAssertEqual(AstroVideoControlsPlacement.verticalOffset(container: 200, controls: 60, top: 50, reservedBottom: 170, preferBottom: true), 70)
        XCTAssertEqual(AstroVideoControlsPlacement.verticalOffset(container: 800, controls: 60, top: 50, reservedBottom: 170, preferBottom: false), 370)
    }

    func testCombinedGalleryMergesOnlySharedWindowAndDeduplicates() {
        let entries = AstroGalleryMerge.orderedWindow([10, 20, 32, 90], [20, 21, 28, 40], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, true), hasLater: (true, true))
        XCTAssertEqual(entries, [20, 21, 28, 32, 40])
        let completeHistory = AstroGalleryMerge.orderedWindow([1, 4], [2, 4, 5], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, false), hasLater: (false, false))
        XCTAssertEqual(completeHistory, [1, 2, 4, 5])
        let filteredBoundary = AstroGalleryMerge.orderedWindow([10, 20, 32, 90], [20, 21, 28, 40], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, true), hasLater: (true, true), including: { $0 != 20 && $0 != 40 })
        XCTAssertEqual(filteredBoundary, [21, 28, 32])
    }

    func testMediaCameraDefaultsAndSelectionsPersist() throws {
        let suite = "AstroMediaSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroMediaSettings(defaults: defaults)
        XCTAssertEqual(settings.roundCamera, .front)
        XCTAssertTrue(settings.roundLastUsedFront)
        XCTAssertNil(settings.storyCamera.frontOverride)
        XCTAssertFalse(settings.confirmOutgoingCall)
        XCTAssertNil(settings.roundBitrate.bitsPerSecond)
        settings.roundBitrate = .high
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).roundBitrate.bitsPerSecond, 1_800_000)
        XCTAssertEqual(settings.capturedPhotoJPEG.quality, 0.93)
        XCTAssertFalse(settings.capturedPhotoHD)
        XCTAssertFalse(settings.higherVideoQuality)
        settings.higherVideoQuality = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).higherVideoQuality)
        XCTAssertFalse(settings.galleryPhotoHD)
        settings.capturedPhotoJPEG = .compact
        settings.galleryPhotoHD = true
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).capturedPhotoJPEG.quality, 0.78)
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).galleryPhotoHD)
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).capturedPhotoHD)
        XCTAssertTrue(settings.galleryCamera)
        XCTAssertTrue(settings.galleryLiveCameraPreview)
        settings.galleryLiveCameraPreview = false
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).galleryCamera)
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).galleryLiveCameraPreview)
        XCTAssertFalse(settings.roundBuiltInMicrophone)
        XCTAssertFalse(settings.voiceBuiltInMicrophone)
        settings.roundBuiltInMicrophone = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).roundBuiltInMicrophone)
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).voiceBuiltInMicrophone)

        settings.roundCamera = .lastUsed
        settings.roundLastUsedFront = false
        settings.storyCamera = .front
        settings.confirmOutgoingCall = true
        let reopened = AstroMediaSettings(defaults: defaults)
        XCTAssertEqual(reopened.roundCamera.initialFrontCamera(lastUsedFront: reopened.roundLastUsedFront), false)
        XCTAssertEqual(reopened.storyCamera.frontOverride, true)
        XCTAssertTrue(reopened.confirmOutgoingCall)

        settings.roundCamera = .ask
        XCTAssertNil(reopened.roundCamera.initialFrontCamera(lastUsedFront: true))
        defaults.set("unknown", forKey: "AstroGram.roundCamera")
        XCTAssertEqual(reopened.roundCamera, .front)
    }

    func testStorageModeRequestPersistsAndCanBeCleared() throws {
        let suite = "AstroStorageModeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertNil(settings.storageModeRequest)
        settings.storageModeRequest = .shared
        XCTAssertEqual(AstroSettings(defaults: defaults).storageModeRequest, .shared)
        settings.storageModeRequest = nil
        XCTAssertNil(AstroSettings(defaults: defaults).storageModeRequest)
    }

    func testPasscodeMigrationCopiesAndRollsBackOnlyNewItems() throws {
        let credential = Data("{\"version\":1,\"id\":\"test\"}".utf8)
        let source = ["credential": credential, "device": Data("device".utf8)]
        var target: [String: Data] = ["device": Data("device".utf8)]
        let rollback = try astroCopyPasscodeItems(readSource: { source[$0] }, readDestination: { target[$0] }, writeDestination: { target[$0] = $1 }, deleteDestination: { target.removeValue(forKey: $0) })
        XCTAssertEqual(target["credential"], credential)
        rollback()
        XCTAssertNil(target["credential"])
        XCTAssertEqual(target["device"], source["device"])
    }

    func testPasscodeMigrationRefusesConflictsAndBiometrics() throws {
        let credential = Data("{\"version\":1,\"id\":\"test\"}".utf8)
        let biometric = Data("{\"version\":1,\"id\":\"test\",\"biometricAccount\":\"biometric.test\"}".utf8)
        var writes = 0
        XCTAssertThrowsError(try astroCopyPasscodeItems(readSource: { $0 == "credential" ? credential : nil }, readDestination: { $0 == "credential" ? Data("other".utf8) : nil }, writeDestination: { _, _ in writes += 1 }, deleteDestination: { _ in })) { error in
            XCTAssertEqual(error as? AstroPasscodeMigrationError, .destinationConflict)
        }
        XCTAssertThrowsError(try astroCopyPasscodeItems(readSource: { $0 == "credential" ? biometric : nil }, readDestination: { _ in nil }, writeDestination: { _, _ in writes += 1 }, deleteDestination: { _ in })) { error in
            XCTAssertEqual(error as? AstroPasscodeMigrationError, .biometricMigrationUnavailable)
        }
        XCTAssertEqual(writes, 0)
    }
    func testSharedMigrationRetainsStandaloneCopyAndPinsSharedIdentity() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("group/app", isDirectory: true)
        let scope = UUID().uuidString
        let old = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.test", sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }, makeScope: { scope })
        let database = old.baseURL.appendingPathComponent("telegram-data/database")
        try FileManager.default.createDirectory(at: database.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("session".utf8).write(to: database)
        let legacyMarker = old.baseURL.appendingPathComponent(".storage-identity")
        try Data("standalone-keychain-namespace".utf8).write(to: legacyMarker)
        var migrated = false
        try AstroStartupStorage.migrateStandaloneToShared(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available }, migrateKeychain: { sourceScope, group, sharedScope in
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
        let reopened = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(reopened.mode, .shared)
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGram/.storage-identity.standalone").path))
        try AstroStartupStorage.restoreMode(.standalone, applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(try AstroStartupStorage.currentMode(applicationSupportURL: support), .standalone)
        try AstroStartupStorage.restoreMode(.shared, applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(try AstroStartupStorage.currentMode(applicationSupportURL: support), .shared)
        XCTAssertThrowsError(try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .identityMissing }))
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
    }

    func testSharedMigrationFailureKeepsStandaloneIdentityAndDatabase() throws {
        enum Failure: Error { case keychain }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("group/app", isDirectory: true)
        let scope = UUID().uuidString
        let old = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.test", sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }, makeScope: { scope })
        let database = old.baseURL.appendingPathComponent("telegram-data/database")
        try FileManager.default.createDirectory(at: database.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("session".utf8).write(to: database)
        XCTAssertThrowsError(try AstroStartupStorage.migrateStandaloneToShared(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available }, migrateKeychain: { _, _, _ in throw Failure.keychain }))
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.path))
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
        let reopened = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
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
        try astroCopyStorage(source: source, destination: destination)
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("nested/database")), payload)
        XCTAssertEqual(try Data(contentsOf: source.appendingPathComponent("nested/database")), payload)
        XCTAssertThrowsError(try astroCopyStorage(source: source, destination: destination)) { error in
            XCTAssertEqual(error as? AstroStorageCopyError, .destinationExists)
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
        try astroCopyStorage(source: source, destination: destination)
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
        try astroCopyStorage(source: source, destination: destination)
        XCTAssertTrue(FileManager.default.fileExists(atPath: pipe.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.appendingPathComponent("telegram-data/broadcast-coordination/0-audio-123").path))
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("telegram-data/broadcast-coordination/ordinary")), Data("keep".utf8))
        XCTAssertEqual(mkfifo(source.appendingPathComponent("unexpected-pipe").path, 0o600), 0)
        let secondDestination = root.appendingPathComponent("second-destination")
        XCTAssertThrowsError(try astroCopyStorage(source: source, destination: secondDestination))
        XCTAssertFalse(FileManager.default.fileExists(atPath: secondDestination.path))
    }

    func testStorageCopyRejectsSymbolicLinksWithoutPublishingDestination() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source", isDirectory: true)
        let destination = root.appendingPathComponent("shared/data", isDirectory: true)
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: source.appendingPathComponent("link"), withDestinationURL: root)
        XCTAssertThrowsError(try astroCopyStorage(source: source, destination: destination))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
    }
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

    func testHiddenNavigationDefaultsOffAndPersists() throws {
        let suite = "AstroGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.hideTabBar)
        settings.hideTabBar = true
        XCTAssertTrue(AstroSettings(defaults: defaults).hideTabBar)
        settings.hideTabBar = false
        XCTAssertFalse(settings.hideTabBar)
    }

    func testRecentOnlineObservationRejectsStaleAndFutureActivity() {
        XCTAssertTrue(AstroSettings.isRecentOnlineObservation(activityTimestamp: 1_000, now: 1_000))
        XCTAssertTrue(AstroSettings.isRecentOnlineObservation(activityTimestamp: 970, now: 1_000))
        XCTAssertFalse(AstroSettings.isRecentOnlineObservation(activityTimestamp: 969, now: 1_000))
        XCTAssertFalse(AstroSettings.isRecentOnlineObservation(activityTimestamp: 1_001, now: 1_000))
        XCTAssertFalse(AstroSettings.isRecentOnlineObservation(activityTimestamp: .min, now: .max))
    }

    func testObservedEventSettingsAreAccountScopedAndRetainLegacyChoice() throws {
        let suite = "AstroSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertTrue(settings.saveObservedActivity(accountId: 1))
        XCTAssertTrue(settings.saveReadDates(accountId: 2))
        settings.saveObservedActivity = false
        settings.saveReadDates = false
        XCTAssertFalse(settings.saveObservedActivity(accountId: 1))
        XCTAssertFalse(settings.saveReadDates(accountId: 2))
        settings.setSaveObservedActivity(true, accountId: 1)
        settings.setSaveReadDates(true, accountId: 2)
        let restored = AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertTrue(restored.saveObservedActivity(accountId: 1))
        XCTAssertFalse(restored.saveObservedActivity(accountId: 2))
        XCTAssertFalse(restored.saveReadDates(accountId: 1))
        XCTAssertTrue(restored.saveReadDates(accountId: 2))
    }

    func testObservedActivityAndReadDatesDefaultOnAndPersistExplicitChoices() throws {
        let suite = "AstroSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertTrue(settings.saveObservedActivity)
        XCTAssertTrue(settings.saveReadDates)
        settings.saveObservedActivity = false
        settings.saveReadDates = false
        let restored = AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertFalse(restored.saveObservedActivity)
        XCTAssertFalse(restored.saveReadDates)
    }

    func testStoryCameraSwipeDefaultsEnabledAndPersists() throws {
        let suite = "AstroGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.disableStorySwipe)
        settings.disableStorySwipe = true
        XCTAssertTrue(AstroSettings(defaults: defaults).disableStorySwipe)
        settings.disableStorySwipe = false
        XCTAssertFalse(settings.disableStorySwipe)
    }

    func testTranslationProviderDefaultsToTelegramAndPersists() throws {
        let suite = "AstroGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertEqual(settings.translationProvider, .telegram)
        for provider in [AstroTranslationProvider.google, .system, .telegram] {
            settings.translationProvider = provider
            XCTAssertEqual(AstroSettings(defaults: defaults).translationProvider, provider)
        }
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
