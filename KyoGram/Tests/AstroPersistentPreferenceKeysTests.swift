import TelegramCore
import TelegramUIPreferences
import XCTest

final class AstroPersistentPreferenceKeysTests: XCTestCase {
    func testQRLookDoesNotReplacePersistedNotificationPrivacy() {
        let oldPrivacyKey = applicationSpecificPreferencesKey(24)
        let currentPrivacyKey = ApplicationSpecificPreferencesKeys.astroNotificationDisplaySettings
        let qrKey = ApplicationSpecificPreferencesKeys.qrStudioLook
        XCTAssertEqual(oldPrivacyKey, currentPrivacyKey)
        XCTAssertNotEqual(currentPrivacyKey, qrKey)

        // A pre-upgrade preference value must remain at the same physical key after
        // a QR save. The isolation property is independent of the encoded payload.
        var store = [oldPrivacyKey: true]
        store[qrKey] = false
        XCTAssertEqual(store[currentPrivacyKey], true)
        XCTAssertEqual(store[qrKey], false)
        XCTAssertEqual(store.count, 2)
        for key in [ApplicationSpecificPreferencesKeys.messageWidgetStorageIndex, ApplicationSpecificPreferencesKeys.dictationLanguageUsage, ApplicationSpecificPreferencesKeys.messageWidgetBotProfileStorageIndex] {
            XCTAssertNotEqual(key, currentPrivacyKey)
            XCTAssertNotEqual(key, qrKey)
        }
    }
}
