import KyoSettings
import Foundation
import XCTest

final class KyoPrivacySettingsTests: XCTestCase {
    private func makeDefaults() throws -> (UserDefaults, String) {
        let suite = "KyoPrivacySettingsTests.\(UUID().uuidString)"
        return (try XCTUnwrap(UserDefaults(suiteName: suite)), suite)
    }

    func testLocalBadgeLastVisibleAndNewArrivals() throws {
        let stored = try JSONEncoder().encode(KyoLocalReadMark(throughId: 50))
        let mark = try JSONDecoder().decode(KyoLocalReadMark.self, from: stored)
        // Opening and leaving the chat clears the old count without needing history again.
        XCTAssertEqual(mark.remainingCount(serverRead: 10, serverCount: 6, topId: 50) { _ in
            XCTFail("Top already viewed"); return (0, false)
        }, 0)
        // Two incoming records, an outgoing at 71, and message-id gaps are not ten or thirty unread.
        let incoming: [Int32] = [54, 80]
        XCTAssertEqual(mark.remainingCount(serverRead: 10, serverCount: 8, topId: 80) { range in
            (incoming.filter(range.contains).count, false)
        }, 2)
        // A server-side read on another device overtakes our mark. It must win.
        XCTAssertEqual(mark.remainingCount(serverRead: 60, serverCount: 1, topId: 80) { _ in
            XCTFail("Local mark is stale"); return (0, false)
        }, 1)
    }

    func testLocalBadgeConservativeWithMissingHistory() {
        let mark = KyoLocalReadMark(throughId: 50)
        let unread = mark.remainingCount(serverRead: 10, serverCount: 6, topId: 80) { range in
            if range == 51...80 { return (1, true) }
            XCTAssertEqual(range, 11...50)
            return (4, true)
        }
        // One new message is cached and another is unknown: don't silently hide it.
        XCTAssertEqual(unread, 2)
        XCTAssertEqual(mark.remainingCount(serverRead: 10, serverCount: 0, topId: 80) { _ in
            XCTFail("No count to project"); return (0, false)
        }, 0)
    }

    func testDefaultsAndSeparateActivitySwitches() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let account = KyoPrivacySettings(accountId: 101, defaults: defaults)
        XCTAssertTrue(account.publishes(.typing))
        XCTAssertTrue(account.publishes(.recording))
        XCTAssertTrue(account.publishes(.uploading))

        account.suppressTyping = true
        XCTAssertFalse(account.publishes(.typing))
        XCTAssertTrue(account.publishes(.recording))
        XCTAssertTrue(account.publishes(.uploading))

        account.suppressTyping = false
        account.suppressRecording = true
        XCTAssertTrue(account.publishes(.typing))
        XCTAssertFalse(account.publishes(.recording))
        XCTAssertTrue(account.publishes(.uploading))

        account.suppressRecording = false
        account.suppressUploading = true
        XCTAssertTrue(account.publishes(.typing))
        XCTAssertTrue(account.publishes(.recording))
        XCTAssertFalse(account.publishes(.uploading))
    }

    func testGhostExceptionAffectsOnlyOneChatInOneAccount() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)
        first.ghostMode = true
        second.ghostMode = true
        first.silentSend = .ghostOnly
        first.suppressRecording = true
        first.setGhostException(true, peerId: 555)
        XCTAssertTrue(first.publishes(.typing, peerId: 555))
        XCTAssertFalse(first.publishes(.typing, peerId: 556))
        XCTAssertFalse(second.publishes(.typing, peerId: 555))
        XCTAssertFalse(first.publishes(.recording, peerId: 555))
        XCTAssertTrue(first.automaticallyReadsPrivateChat(peerId: 555))
        XCTAssertFalse(first.automaticallyReadsPrivateChat(peerId: 556))
        XCTAssertFalse(first.defaultsToSilentSending(peerId: 555))
        XCTAssertTrue(first.defaultsToSilentSending(peerId: 556))
        first.suppressAutomaticRead = true
        XCTAssertFalse(first.automaticallyReadsPrivateChat(peerId: 555))
        first.setGhostException(false, peerId: 555)
        XCTAssertFalse(first.publishes(.typing, peerId: 555))
    }

    func testStopWordsNormalizeAndStayLocalToAccount() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)
        XCTAssertTrue(first.privateChatStopWords.isEmpty)
        first.setPrivateChatStopWords(" price alert, CAFE, café, , separate phrase ")
        XCTAssertEqual(first.privateChatStopWords, ["price alert", "CAFE", "separate phrase"])
        XCTAssertTrue(KyoPrivacySettings.containsPrivateChatStopWord("New PRICE ALERT", terms: first.privateChatStopWords))
        XCTAssertTrue(KyoPrivacySettings.containsPrivateChatStopWord("Café closed today", terms: first.privateChatStopWords))
        XCTAssertFalse(KyoPrivacySettings.containsPrivateChatStopWord("A daily summary", terms: first.privateChatStopWords))
        XCTAssertFalse(KyoPrivacySettings.containsPrivateChatStopWord("Café closed today", terms: second.privateChatStopWords))
        first.setPrivateChatStopWords("")
        XCTAssertTrue(first.privateChatStopWords.isEmpty)
    }

    func testWebTransportWarningIsOptInAndOnlyForHTTP() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)
        XCTAssertFalse(first.warnsAboutWebTransport(scheme: "http"))
        first.requireWebWarnings = true
        XCTAssertTrue(first.warnsAboutWebTransport(scheme: "http"))
        XCTAssertTrue(first.warnsAboutWebTransport(scheme: "HTTP"))
        XCTAssertFalse(first.warnsAboutWebTransport(scheme: "https"))
        XCTAssertFalse(first.warnsAboutWebTransport(scheme: "tg"))
        XCTAssertFalse(first.warnsAboutWebTransport(scheme: nil))
        XCTAssertFalse(second.warnsAboutWebTransport(scheme: "http"))
    }

    func testMarkReadAfterReplyRequiresSeparateOptIn() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)
        first.ghostMode = true
        XCTAssertFalse(first.markPrivateChatReadAfterReply)
        first.markPrivateChatReadAfterReply = true
        XCTAssertTrue(first.markPrivateChatReadAfterReply)
        XCTAssertFalse(first.automaticallyReadsPrivateChats)
        XCTAssertFalse(second.markPrivateChatReadAfterReply)
    }

    func testHidePhoneIsNotSharedWithAnotherAccount() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)
        XCTAssertFalse(first.hidePhoneInSettings)
        first.hidePhoneInSettings = true
        XCTAssertTrue(KyoPrivacySettings(accountId: 101, defaults: defaults).hidePhoneInSettings)
        XCTAssertFalse(second.hidePhoneInSettings)
    }

    func testSilentSendUsesOnlyTheSelectedMode() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)
        XCTAssertFalse(first.defaultsToSilentSending)
        first.ghostMode = true
        XCTAssertFalse(first.defaultsToSilentSending)
        first.silentSend = .ghostOnly
        XCTAssertTrue(first.defaultsToSilentSending)
        first.ghostMode = false
        XCTAssertFalse(first.defaultsToSilentSending)
        first.silentSend = .always
        XCTAssertTrue(first.defaultsToSilentSending)
        XCTAssertFalse(second.defaultsToSilentSending)
    }

    func testManualReadConfirmationDoesNotChangeAutomaticReadPolicy() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)
        XCTAssertTrue(first.automaticallyReadsPrivateChats)
        XCTAssertFalse(first.confirmManualRead)

        first.confirmManualRead = true
        XCTAssertTrue(first.automaticallyReadsPrivateChats)
        XCTAssertTrue(first.confirmManualRead)

        first.suppressAutomaticRead = true
        XCTAssertFalse(first.automaticallyReadsPrivateChats)
        XCTAssertTrue(second.automaticallyReadsPrivateChats)
        XCTAssertFalse(second.confirmManualRead)

        first.suppressAutomaticRead = false
        first.ghostMode = true
        XCTAssertFalse(first.automaticallyReadsPrivateChats)
        first.ghostMode = false
        XCTAssertTrue(first.automaticallyReadsPrivateChats)
        XCTAssertTrue(first.confirmManualRead)
    }

    func testGhostKeepsIndividualSettingsAndOtherAccountsUnchanged() throws {
        let (defaults, suite) = try self.makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = KyoPrivacySettings(accountId: 101, defaults: defaults)
        let second = KyoPrivacySettings(accountId: 202, defaults: defaults)

        first.suppressTyping = true
        first.ghostMode = true
        XCTAssertFalse(first.publishes(.typing))
        XCTAssertFalse(first.publishes(.recording))
        XCTAssertFalse(first.publishes(.uploading))
        XCTAssertTrue(second.publishes(.typing))
        XCTAssertTrue(second.publishes(.recording))
        XCTAssertTrue(second.publishes(.uploading))

        let reloaded = KyoPrivacySettings(accountId: 101, defaults: defaults)
        XCTAssertTrue(reloaded.ghostMode)
        reloaded.ghostMode = false
        XCTAssertFalse(reloaded.publishes(.typing))
        XCTAssertTrue(reloaded.publishes(.recording))
        XCTAssertTrue(reloaded.publishes(.uploading))
    }

    func testSilentSendPostsOnlyWhenChanged() throws {
        let suite = "KyoPrivacySilentSend.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let privacy = KyoPrivacySettings(accountId: 777, defaults: defaults)
        let received = expectation(description: "only actual silentSend changes notify")
        received.expectedFulfillmentCount = 2
        received.assertForOverFulfill = true
        let token = NotificationCenter.default.addObserver(forName: KyoPrivacySettings.publicationDidChange, object: nil, queue: nil) { notification in
            if (notification.object as? NSNumber)?.int64Value == 777 { received.fulfill() }
        }
        defer { NotificationCenter.default.removeObserver(token) }
        privacy.silentSend = .never
        privacy.silentSend = .ghostOnly
        privacy.silentSend = .ghostOnly
        privacy.silentSend = .always
        wait(for: [received], timeout: 1)
    }
}
