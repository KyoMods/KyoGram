import AstroSettings
import Foundation
import XCTest

final class AstroPreferenceUpgradeTests: XCTestCase {
    // Literal keys/values written by the 13.0 release. Do not construct them
    // with current key builders: a simultaneous writer/reader rename must fail.
    func testReadsPriorReleaseInPlaceWithoutOverwritingStoredChoices() throws {
        let suite = "KyoPreferenceUpgradeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy: [String: NSNumber] = [
            "AstroGram.hideTabBar": true,
            "AstroGram.saveReadDates": false,
            "AstroGram.chatList.rememberFolder": true,
            "AstroGram.chatList.lastFolder.42": 0,
            "AstroGram.ChatOptions.42.533": true,
            "AstroGram.privacy.7.ghostMode": true,
            "AstroGram.profileDecoration.7.avatarRing": true,
            "AstroGram.profile.identifiers": true
        ]
        defaults.setPersistentDomain(legacy, forName: suite)

        let settings = AstroSettings(defaults: defaults)
        XCTAssertTrue(settings.hideTabBar)
        XCTAssertFalse(settings.saveReadDates) // Missing defaults to true.
        XCTAssertEqual(AstroChatListPreferences(defaults: defaults).rememberedSelection(accountId: 42), 0)
        let chat = AstroChatOptions(defaults: defaults)
        XCTAssertTrue(chat.contains(.hideRecordingButton, accountId: 42))
        XCTAssertFalse(chat.contains(.hideRecordingButton, accountId: 43))
        XCTAssertTrue(AstroPrivacySettings(accountId: 7, defaults: defaults).ghostMode)
        let profile = AstroProfilePreferences(defaults: defaults)
        XCTAssertTrue(profile.decoration(.avatarRing, accountRecordId: 7))
        XCTAssertFalse(profile.decoration(.avatarRing, accountRecordId: 8))
        XCTAssertTrue(profile[.peerId])
        XCTAssertTrue(profile[.photoDataCenter])
        let persisted = try XCTUnwrap(defaults.persistentDomain(forName: suite))
        XCTAssertEqual(persisted as? [String: NSNumber], legacy)

        // A post-update opt-out supersedes its inherited value, but only for
        // this one setting. Reopening must not re-enable it from the old key.
        profile[.peerId] = false
        let reopened = AstroProfilePreferences(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertFalse(reopened[.peerId])
        XCTAssertTrue(reopened[.photoDataCenter])
    }
}
