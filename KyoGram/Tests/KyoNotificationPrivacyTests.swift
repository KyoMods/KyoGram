import XCTest

final class KyoNotificationPrivacyTests: XCTestCase {
    func testAccountNameUsesSingleUnicodeArrow() {
        XCTAssertEqual(kyoNotificationTitle("Евгений", recipientAccountName: "X"), "Евгений → X")
        XCTAssertEqual(kyoNotificationTitle("Евгений", recipientAccountName: nil), "Евгений")
        XCTAssertEqual(kyoNotificationTitle("Евгений", recipientAccountName: ""), "Евгений")
    }
    func testPreviewRequiresUnlockedVisibleNonSecretChat() {
        let allowed = kyoNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: true, peerPreviews: true, isSecretChat: false)
        XCTAssertTrue(allowed.showName)
        XCTAssertTrue(allowed.showText)
        let locked = kyoNotificationPrivacy(isPasscodeLocked: true, displayName: true, displayPreviews: true, peerPreviews: true, isSecretChat: false)
        XCTAssertFalse(locked.showName)
        XCTAssertFalse(locked.showText)
        let secret = kyoNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: true, peerPreviews: true, isSecretChat: true)
        XCTAssertFalse(secret.showName)
        XCTAssertFalse(secret.showText)
        let hiddenName = kyoNotificationPrivacy(isPasscodeLocked: false, displayName: false, displayPreviews: true, peerPreviews: true, isSecretChat: false)
        XCTAssertFalse(hiddenName.showText)
        let hiddenPreview = kyoNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: false, peerPreviews: true, isSecretChat: false)
        XCTAssertTrue(hiddenPreview.showName)
        XCTAssertFalse(hiddenPreview.showText)
        let peerHidden = kyoNotificationPrivacy(isPasscodeLocked: false, displayName: true, displayPreviews: true, peerPreviews: false, isSecretChat: false)
        XCTAssertFalse(peerHidden.showText)
    }
    func testRecipientNameRespectsPreferencesAndNeverWidensLockScreenDisclosure() {
        XCTAssertTrue(kyoNotificationShowsRecipient(showPreviews: true, accountCount: 2, hideRecipientAccount: false))
        XCTAssertFalse(kyoNotificationShowsRecipient(showPreviews: true, accountCount: 2, hideRecipientAccount: true))
        XCTAssertFalse(kyoNotificationShowsRecipient(showPreviews: false, accountCount: 2, hideRecipientAccount: false))
        XCTAssertFalse(kyoNotificationShowsRecipient(showPreviews: false, accountCount: 2, hideRecipientAccount: true))
        XCTAssertFalse(kyoNotificationShowsRecipient(showPreviews: true, accountCount: 1, hideRecipientAccount: false))
    }

}
