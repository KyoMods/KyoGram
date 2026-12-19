import AstroSettings
import Foundation
import XCTest

final class AstroChatOptionsTests: XCTestCase {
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
