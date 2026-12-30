import KyoSettings
import Foundation
import XCTest

final class KyoPreferenceUpgradeTests: XCTestCase {
    // Literal KyoGram preference keys/values. Do not construct them with
    // current key builders: unintended key drift must fail this check.
    func testReadsPriorReleaseInPlaceWithoutOverwritingStoredChoices() throws {
        let suite = "KyoPreferenceUpgradeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy: [String: NSNumber] = [
            "KyoGram.hideTabBar": true,
            "KyoGram.saveReadDates": false,
            "KyoGram.chatList.rememberFolder": true,
            "KyoGram.chatList.lastFolder.42": 0,
            "KyoGram.ChatOptions.42.533": true,
            "KyoGram.privacy.7.ghostMode": true,
            "KyoGram.profileDecoration.7.avatarRing": true,
            "KyoGram.profile.identifiers": true
        ]
        defaults.setPersistentDomain(legacy, forName: suite)

        let settings = KyoSettings(defaults: defaults)
        XCTAssertTrue(settings.hideTabBar)
        XCTAssertFalse(settings.saveReadDates) // Missing defaults to true.
        XCTAssertEqual(KyoChatListPreferences(defaults: defaults).rememberedSelection(accountId: 42), 0)
        let chat = KyoChatOptions(defaults: defaults)
        XCTAssertTrue(chat.contains(.hideRecordingButton, accountId: 42))
        XCTAssertFalse(chat.contains(.hideRecordingButton, accountId: 43))
        XCTAssertTrue(KyoPrivacySettings(accountId: 7, defaults: defaults).ghostMode)
        let profile = KyoProfilePreferences(defaults: defaults)
        XCTAssertTrue(profile.decoration(.avatarRing, accountRecordId: 7))
        XCTAssertFalse(profile.decoration(.avatarRing, accountRecordId: 8))
        XCTAssertTrue(profile[.peerId])
        XCTAssertTrue(profile[.photoDataCenter])
        let persisted = try XCTUnwrap(defaults.persistentDomain(forName: suite))
        XCTAssertEqual(persisted as? [String: NSNumber], legacy)

        // A post-update opt-out supersedes its inherited value, but only for
        // this one setting. Reopening must not re-enable it from the old key.
        profile[.peerId] = false
        let reopened = KyoProfilePreferences(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertFalse(reopened[.peerId])
        XCTAssertTrue(reopened[.photoDataCenter])
    }
}
