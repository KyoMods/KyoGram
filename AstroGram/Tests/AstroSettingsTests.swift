import AstroSettings
import Foundation
import Darwin
import XCTest

final class AstroSettingsTests: XCTestCase {
    func testAstroChatEffectsHonorLocalAccountAndAccessibility() throws {
        let suite = "AstroChatEffects.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertFalse(effects.usesBubbleGlow(accountId: 1, reduceTransparency: false, increaseContrast: false))
        XCTAssertTrue(effects.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: false))
        XCTAssertFalse(effects.usesDeleteParticles(accountId: 1, supported: false, reduceMotion: false))
        XCTAssertFalse(effects.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: true))
        effects.setEnabled(.bubbleGlow, enabled: true, accountId: 1)
        effects.setEnabled(.hideDeleteParticles, enabled: true, accountId: 1)
        let restored = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertTrue(restored.usesBubbleGlow(accountId: 1, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(restored.usesBubbleGlow(accountId: 1, reduceTransparency: true, increaseContrast: false))
        XCTAssertFalse(restored.usesBubbleGlow(accountId: 1, reduceTransparency: false, increaseContrast: true))
        XCTAssertFalse(restored.usesBubbleGlow(accountId: 2, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(restored.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: false))
        XCTAssertTrue(restored.usesDeleteParticles(accountId: 2, supported: true, reduceMotion: false))
        for effect in [AstroChatEffect.sendLandingPulse, .risingMessageText, .typingWave] {
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: false))
            restored.setEnabled(effect, enabled: true, accountId: 1)
            XCTAssertTrue(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: false))
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: true))
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 2, reduceMotion: false))
        }
    }

    func testAstroMiniAvatarRequiresOptInAndVisibleGroupAuthor() throws {
        let suite = "AstroMiniAvatar.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        effects.setEnabled(.authorMiniAvatar, enabled: true, accountId: 1)
        XCTAssertTrue(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 2, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: false, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 110.0))
        XCTAssertEqual(AstroChatEffectsPreferences.miniAvatarNameWidth(availableAfterStockBadges: 100.0, extraBadgeWidth: 23.0), 44.0)
        XCTAssertNil(AstroChatEffectsPreferences.miniAvatarNameWidth(availableAfterStockBadges: 100.0, extraBadgeWidth: 24.0))
    }

    func testAstroInlineGlassKeepsSemanticAndAccessibleButtonsStock() throws {
        let suite = "AstroInlineGlass.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertEqual(effects.inlineButtonGlass(accountId: 1), .stock)
        for style in [AstroInlineButtonGlass.system, .tinted, .stock] {
            effects.setInlineButtonGlass(style, accountId: 1)
            let restored = AstroChatEffectsPreferences(defaults: defaults)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: false, increaseContrast: false), style)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: false, reduceTransparency: false, increaseContrast: false), .stock)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: true, increaseContrast: false), .stock)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: false, increaseContrast: true), .stock)
            XCTAssertEqual(restored.inlineButtonGlass(accountId: 2), .stock)
        }
    }

    func testAstroPreviewCleanupIsOptInAndClaimsOnlyOncePerInterval() throws {
        let suite = "AstroPreviewCache.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroPreviewCachePreferences(defaults: defaults)
        let now = Date(timeIntervalSince1970: 1_000_000)
        let afterWeek = now.addingTimeInterval(7 * 24 * 60 * 60)
        preferences.setCategories([.videoFirstFrames], accountId: 1)
        XCTAssertTrue(preferences.claimDueCategories(accountId: 1, now: afterWeek).isEmpty)
        preferences.setInterval(.weekly, accountId: 1, now: now)
        XCTAssertTrue(preferences.claimDueCategories(accountId: 1, now: afterWeek.addingTimeInterval(-1)).isEmpty)
        XCTAssertTrue(preferences.claimDueCategories(accountId: 2, now: afterWeek).isEmpty)
        XCTAssertEqual(preferences.claimDueCategories(accountId: 1, now: afterWeek), [.videoFirstFrames])
        XCTAssertTrue(preferences.claimDueCategories(accountId: 1, now: afterWeek).isEmpty)
    }

    func testAstroLocalFoldersNormalizeAndSeparateAccounts() throws {
        let suite = "AstroFolders.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AstroLocalFolders(defaults: defaults)
        var folder = AstroLocalFolder(title: " Work\nToday ", peerIds: [9, 8, 9], requiresOwnerAuthentication: true)
        XCTAssertEqual(store.write(folder, accountId: 1).first?.title, "Work Today")
        XCTAssertEqual(store.folders(accountId: 1).first?.peerIds, [9, 8])
        XCTAssertTrue(store.folders(accountId: 1).first?.requiresOwnerAuthentication == true)
        XCTAssertTrue(store.folders(accountId: 2).isEmpty)
        folder.title = "Renamed"
        XCTAssertEqual(store.write(folder, accountId: 1).map(\.title), ["Renamed"])
        XCTAssertTrue(store.remove(folder.id, accountId: 2).isEmpty)
        XCTAssertEqual(store.folders(accountId: 1).count, 1)
        XCTAssertTrue(store.remove(folder.id, accountId: 1).isEmpty)
    }

    func testAstroAllAccountsKeepsIdenticalPeersInDistinctAccounts() {
        let a = AstroLocalFolders.accountChatKey(accountRecordId: 7, peerId: 90)
        let b = AstroLocalFolders.accountChatKey(accountRecordId: 8, peerId: 90)
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(a, AstroLocalFolders.accountChatKey(accountRecordId: 7, peerId: 90))
    }

    func testAstroSmartFolderFiltersUseOnlyExplicitSignals() {
        XCTAssertTrue(AstroSmartFolder.unreadPrivate.matches(isPrivate: true, unread: true, mentioned: false, lastWasIncoming: false))
        XCTAssertFalse(AstroSmartFolder.unreadPrivate.matches(isPrivate: false, unread: true, mentioned: true, lastWasIncoming: true))
        XCTAssertTrue(AstroSmartFolder.mentions.matches(isPrivate: false, unread: false, mentioned: true, lastWasIncoming: false))
        XCTAssertTrue(AstroSmartFolder.awaitingReply.matches(isPrivate: true, unread: false, mentioned: false, lastWasIncoming: true))
        XCTAssertFalse(AstroSmartFolder.awaitingReply.matches(isPrivate: true, unread: true, mentioned: false, lastWasIncoming: false))
    }

    func testAstroPresentationPreferencesPreserveStockDefaults() throws {
        let suite = "AstroPresentation.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroSettings(defaults: defaults)
        XCTAssertFalse(preferences.classicSettingsAppearance)
        XCTAssertTrue(preferences.showStoryRepostAction)
        preferences.classicSettingsAppearance = true
        preferences.showStoryRepostAction = false
        XCTAssertTrue(AstroSettings(defaults: defaults).classicSettingsAppearance)
        XCTAssertFalse(AstroSettings(defaults: defaults).showStoryRepostAction)
    }

    func testAstroLocalRoutesAreAnAllowlistWithoutNavigationParameters() {
        XCTAssertEqual(AstroLocalRoute(url: "astrogram://settings"), .settings)
        XCTAssertEqual(AstroLocalRoute(url: "ASTROGRAM://PROFILE/"), .profile)
        XCTAssertEqual(AstroLocalRoute(url: "astrogram://chat-list"), .chatList)
        XCTAssertEqual(AstroLocalRoute(url: "astrogram://power"), .power)
        for invalid in ["astrogram://unknown", "https://settings", "astrogram://settings?account=2",
                        "astrogram://settings#profile", "astrogram://user@settings", "astrogram://settings:443",
                        "astrogram://%73ettings", "astrogram://settings/child", "astrogram:///settings"] {
            XCTAssertNil(AstroLocalRoute(url: invalid), invalid)
        }
    }

    func testAstroBotNoticesAreOptInAndIsolateAccountAndBot() throws {
        let suite = "AstroBotNotice.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroBotNoticePreferences(defaults: defaults)
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        preferences.setEnabled(true, accountId: 1)
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 1, botId: 3))
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 4, botId: 2))
        preferences.setEnabled(true, accountId: 4)
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 4, botId: 2))
        preferences.setEnabled(false, accountId: 1)
        preferences.setEnabled(true, accountId: 1)
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 4, botId: 2))
    }

    func testAstroRenderBudgetPreservesElapsedTimeAndLowerClientRequests() {
        XCTAssertEqual(AstroPowerPreferences.boundedDisplayFPS(screen: 120, requested: 24, cap: 60), 24)
        XCTAssertEqual(AstroPowerPreferences.boundedDisplayFPS(screen: 120, requested: 60, cap: 30), 30)
        XCTAssertEqual(AstroPowerPreferences.callbackDuration(requested: 1.0 / 60.0, elapsed: 1.0 / 30.0, constrained: true), 1.0 / 30.0)
        XCTAssertEqual(AstroPowerPreferences.callbackDuration(requested: 1.0 / 60.0, elapsed: 1.0 / 30.0, constrained: false), 1.0 / 60.0)
    }

    func testAstroPowerBudgetsOnlyReduceOptionalWork() throws {
        let suite = "AstroPowerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroPowerPreferences(defaults: defaults)
        XCTAssertNil(preferences.requestedFPS(thermal: .critical))
        XCTAssertTrue(preferences.allowsSpeculativeStoryLoading(inForeground: false, thermal: .critical))
        preferences[.cap60] = true
        XCTAssertEqual(preferences.requestedFPS(thermal: .nominal), 60)
        preferences[.thermalAdaptation] = true
        XCTAssertEqual(preferences.requestedFPS(thermal: .serious), 45)
        XCTAssertEqual(preferences.requestedFPS(thermal: .critical), 30)
        preferences[.pauseBackgroundPreviewLoading] = true
        XCTAssertFalse(preferences.allowsSpeculativeStoryLoading(inForeground: false, thermal: .nominal))
        XCTAssertTrue(preferences.allowsSpeculativeStoryLoading(inForeground: true, thermal: .nominal))
        preferences[.protectAtCriticalHeat] = true
        XCTAssertFalse(preferences.allowsSpeculativeStoryLoading(inForeground: true, thermal: .critical))
        XCTAssertTrue(preferences.allowsSpeculativeStoryLoading(inForeground: true, thermal: .serious))
    }

    func testAstroProfileDecorationsRequireExistingContentAndRespectAccessibility() throws {
        let suite = "AstroProfileDecoration.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = AstroProfilePreferences(defaults: defaults)
        for option in AstroProfileDecoration.allCases {
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
            profile.setDecoration(option, enabled: true, accountRecordId: 1)
            XCTAssertTrue(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: false, reduceTransparency: false, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: true, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: true))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 2, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
        }
    }

    func testAstroAvatarRingOnlyDecoratesOwnPhotoWithoutStoryOrExpansion() throws {
        let suite = "AstroProfileRing.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = AstroProfilePreferences(defaults: defaults)
        func uses(_ account: Int64 = 8, own: Bool = true, story: Bool = false, expanded: Bool = false, accessibility: Bool = false) -> Bool {
            return profile.usesOwnPhotoAccentRing(accountRecordId: account, hasOwnPhoto: own, hasStoryIndicator: story, isExpanded: expanded, reduceTransparency: accessibility, increaseContrast: accessibility)
        }
        XCTAssertFalse(uses())
        profile.setDecoration(.avatarRing, enabled: true, accountRecordId: 8)
        XCTAssertTrue(uses())
        XCTAssertFalse(uses(9))
        XCTAssertFalse(uses(own: false))
        XCTAssertFalse(uses(story: true))
        XCTAssertFalse(uses(expanded: true))
        XCTAssertFalse(uses(accessibility: true))
    }

    func testAstroProfileAliasIsLocalAndAccountScoped() throws {
        let suite = "AstroProfileTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroProfilePreferences(defaults: defaults)
        preferences.setAlias("  Test\nName  ", accountId: 1)
        XCTAssertEqual(preferences.alias(accountId: 1), "Test Name")
        XCTAssertNil(preferences.alias(accountId: 2))
        preferences.setAlias(String(repeating: "👩🏿‍🚀", count: 60), accountId: 1)
        XCTAssertEqual(preferences.alias(accountId: 1)?.count, 48)
        preferences.setAlias(" \n ", accountId: 1)
        XCTAssertNil(preferences.alias(accountId: 1))
    }

    func testAstroTelegramRegistrationMonthValidation() {
        let month = AstroProfilePreferences.registrationMonth("12.2022")
        XCTAssertEqual(month?.monthIndex, 11)
        XCTAssertEqual(month?.yearSince1900, 122)
        XCTAssertNil(AstroProfilePreferences.registrationMonth(nil))
        XCTAssertNil(AstroProfilePreferences.registrationMonth("0.2022"))
        XCTAssertNil(AstroProfilePreferences.registrationMonth("13.2022"))
        XCTAssertNil(AstroProfilePreferences.registrationMonth("12.-2147483648"))
    }

    func testAstroChatListPreferencesPersistAndScopeRememberedFolderByAccount() throws {
        let suite = "AstroChatListTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroChatListPreferences(defaults: defaults)
        XCTAssertFalse(preferences[.hideAllChatsTab])
        XCTAssertFalse(preferences.appearance.compactRows)
        preferences[.compactRows] = true
        preferences[.rememberFolder] = true
        preferences.rememberSelection(42, accountId: 1)
        XCTAssertTrue(AstroChatListPreferences(defaults: defaults).appearance.compactRows)
        XCTAssertEqual(preferences.rememberedSelection(accountId: 1), 42)
        XCTAssertNil(preferences.rememberedSelection(accountId: 2))
        preferences[.rememberFolder] = false
        XCTAssertNil(preferences.rememberedSelection(accountId: 1))
        preferences.rememberSelection(7, accountId: 2)
        preferences[.rememberFolder] = true
        XCTAssertNil(preferences.rememberedSelection(accountId: 2))
        preferences.clearRememberedSelection(accountId: 1)
        XCTAssertNil(preferences.rememberedSelection(accountId: 1))
    }

    func testAstroChatListUsesAvailableFolderAndTruncatesByGrapheme() {
        XCTAssertEqual(AstroChatListPreferences.startingSelection(saved: 42, available: [3, 42]), 42)
        XCTAssertEqual(AstroChatListPreferences.startingSelection(saved: 99, available: [3, 42]), 3)
        XCTAssertEqual(AstroChatListPreferences.startingSelection(saved: 99, available: []), AstroChatListPreferences.allChatsId)
        XCTAssertEqual(AstroChatListPreferences.compactTitle("👩🏿‍🚀🚂x", maxCharacters: 2), "👩🏿‍🚀…")
        XCTAssertEqual(AstroChatListPreferences.compactTitle("Work"), "Work")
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
