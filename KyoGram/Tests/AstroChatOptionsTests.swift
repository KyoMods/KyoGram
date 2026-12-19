import AstroSettings
import Foundation
import XCTest

final class AstroChatOptionsTests: XCTestCase {
    func testRememberedForwardOptionsRemainLocalAndCannotApplyUnsupportedChoices() throws {
        let suite = "AstroChatOptionsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        XCTAssertNil(options.savedForwardOptions(accountId: 7))
        let preference = AstroSavedForwardOptions(hideNames: true, hideCaptions: true)
        options.setSavedForwardOptions(preference, accountId: 7)
        XCTAssertEqual(options.savedForwardOptions(accountId: 7), .hideNamesAndCaptions)
        XCTAssertNil(options.savedForwardOptions(accountId: 8))
        XCTAssertFalse(preference.resolved(canHideNames: true, canHideCaptions: false, defaultHideNames: false).hideCaptions)
        XCTAssertFalse(preference.resolved(canHideNames: false, canHideCaptions: true, defaultHideNames: false).hideNames)
        XCTAssertTrue(preference.resolved(canHideNames: true, canHideCaptions: true, defaultHideNames: false).hideCaptions)
        options.setSavedForwardOptions(nil, accountId: 7)
        XCTAssertNil(options.savedForwardOptions(accountId: 7))
    }

    func testDefaultsAndPersistenceAreScopedToOneAccount() throws {
        let suite = "AstroChatOptionsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        XCTAssertTrue(options.enabledOptions(accountId: 10).isEmpty)
        options.set(.timestampSeconds, enabled: true, accountId: 10)
        options.set(.exactViewCounts, enabled: true, accountId: 20)
        XCTAssertEqual(AstroChatOptions(defaults: defaults).enabledOptions(accountId: 10), [.timestampSeconds])
        XCTAssertEqual(options.enabledOptions(accountId: 20), [.exactViewCounts])
        options.set(.timestampSeconds, enabled: false, accountId: 10)
        XCTAssertTrue(options.enabledOptions(accountId: 10).isEmpty)
    }

    func testSwipeDefaultsToReplyAndCanBeSetPerAccount() throws {
        let suite = "AstroChatOptionsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        XCTAssertEqual(options.swipeChoice(accountId: 1), .reply)
        options.setSwipeChoice(.menu, accountId: 1)
        options.setSwipeChoice(.off, accountId: 2)
        XCTAssertEqual(options.swipeChoice(accountId: 1), .menu)
        XCTAssertEqual(options.swipeChoice(accountId: 2), .off)
        XCTAssertEqual(options.swipeChoice(accountId: 3), .reply)
    }

    func testMenuVisibilityPreferencesKeepUpstreamDefaultsAndAccountIsolation() throws {
        let suite = "AstroChatOptionsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        XCTAssertTrue(options.enabledMenuOptions(accountId: 1).isEmpty)
        options.setMenuPreference(.hideReply, enabled: true, accountId: 1)
        options.setMenuPreference(.showLimitedJSON, enabled: true, accountId: 2)
        XCTAssertEqual(options.enabledMenuOptions(accountId: 1), [.hideReply])
        XCTAssertEqual(options.enabledMenuOptions(accountId: 2), [.showLimitedJSON])
        options.setMenuPreference(.hideReply, enabled: false, accountId: 1)
        XCTAssertTrue(options.enabledMenuOptions(accountId: 1).isEmpty)
    }

    func testStickerSizesAreAccountLocalAndDefaultToRegular() throws {
        let suite = "AstroChatOptionsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        XCTAssertEqual(options.stickerSize(accountId: 10), .regular)
        options.setStickerSize(.compact, accountId: 10)
        options.setStickerSize(.large, accountId: 20)
        XCTAssertLessThan(options.stickerSize(accountId: 10).scale, 1)
        XCTAssertGreaterThan(options.stickerSize(accountId: 20).scale, 1)
        XCTAssertEqual(options.stickerSize(accountId: 30), .regular)
        XCTAssertFalse(options.contains(.hideStickerTimes, accountId: 10))
    }

    func testMediaConfirmationOptionsAreSeparateAndDisabledByDefault() throws {
        let suite = "AstroChatOptionsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        XCTAssertFalse(options.contains(.confirmStickers, accountId: 10))
        XCTAssertFalse(options.contains(.confirmGIFs, accountId: 10))
        options.set(.confirmStickers, enabled: true, accountId: 10)
        XCTAssertTrue(options.contains(.confirmStickers, accountId: 10))
        XCTAssertFalse(options.contains(.confirmGIFs, accountId: 10))
        XCTAssertFalse(options.contains(.confirmStickers, accountId: 20))
        options.set(.confirmGIFs, enabled: true, accountId: 10)
        options.set(.confirmStickers, enabled: false, accountId: 10)
        XCTAssertFalse(options.contains(.confirmStickers, accountId: 10))
        XCTAssertTrue(options.contains(.confirmGIFs, accountId: 10))
    }

    func testTopicAndChannelNavigationAreIndependent() throws {
        let suite = "AstroChatOptionsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        XCTAssertTrue(options.permitsNextUnreadNavigation(isTopic: false, accountId: 10))
        options.set(.disableNextTopic, enabled: true, accountId: 10)
        XCTAssertFalse(options.permitsNextUnreadNavigation(isTopic: true, accountId: 10))
        XCTAssertTrue(options.permitsNextUnreadNavigation(isTopic: false, accountId: 10))
        XCTAssertTrue(options.permitsNextUnreadNavigation(isTopic: true, accountId: 20))
    }
}
