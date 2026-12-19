import XCTest

final class AstroNotificationPrivacyTests: XCTestCase {
    func testAccountNameUsesSingleUnicodeArrow() {
        XCTAssertEqual(astroNotificationTitle("Евгений", recipientAccountName: "X"), "Евгений → X")
        XCTAssertEqual(astroNotificationTitle("Евгений", recipientAccountName: nil), "Евгений")
        XCTAssertEqual(astroNotificationTitle("Евгений", recipientAccountName: ""), "Евгений")
    }
    func testPreviewRequiresUnlockedVisibleNonSecretChat() {
        let allowed = astroNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: true, peerPreviews: true, isSecretChat: false)
        XCTAssertTrue(allowed.showName)
        XCTAssertTrue(allowed.showText)
        let locked = astroNotificationPrivacy(isPasscodeLocked: true, displayName: true, displayPreviews: true, peerPreviews: true, isSecretChat: false)
        XCTAssertFalse(locked.showName)
        XCTAssertFalse(locked.showText)
        let secret = astroNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: true, peerPreviews: true, isSecretChat: true)
        XCTAssertFalse(secret.showName)
        XCTAssertFalse(secret.showText)
        let hiddenName = astroNotificationPrivacy(isPasscodeLocked: false, displayName: false, displayPreviews: true, peerPreviews: true, isSecretChat: false)
        XCTAssertFalse(hiddenName.showText)
        let hiddenPreview = astroNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: false, peerPreviews: true, isSecretChat: false)
        XCTAssertTrue(hiddenPreview.showName)
        XCTAssertFalse(hiddenPreview.showText)
        let peerHidden = astroNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: true, peerPreviews: false, isSecretChat: false)
        XCTAssertFalse(peerHidden.showText)
    }
    func testRecipientNameRespectsPreferencesAndNeverWidensLockScreenDisclosure() {
        XCTAssertTrue(astroNotificationShowsRecipient(showPreviews: true, accountCount: 2, hideRecipientAccount: false))
        XCTAssertFalse(astroNotificationShowsRecipient(showPreviews: true, accountCount: 2, hideRecipientAccount: true))
        XCTAssertFalse(astroNotificationShowsRecipient(showPreviews: false, accountCount: 2, hideRecipientAccount: false))
        XCTAssertFalse(astroNotificationShowsRecipient(showPreviews: false, accountCount: 2, hideRecipientAccount: true))
        XCTAssertFalse(astroNotificationShowsRecipient(showPreviews: true, accountCount: 1, hideRecipientAccount: false))
    }

}
