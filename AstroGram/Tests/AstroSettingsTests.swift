import AstroSettings
import Foundation
import XCTest

final class AstroSettingsTests: XCTestCase {
    func testFAQShortcutDefaultsToOffAndPersistsBothValues() throws {
        let suite = "AstroGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.showFAQShortcut)

        settings.showFAQShortcut = true
        let reopened = AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertTrue(reopened.showFAQShortcut)

        reopened.showFAQShortcut = false
        XCTAssertFalse(settings.showFAQShortcut)
    }
}
