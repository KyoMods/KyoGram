import AstroSettings
import Foundation
import XCTest

final class AstroRootDockTests: XCTestCase {
    func testHiddenNavigationDefaultsOffAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.hideTabBar)
        settings.hideTabBar = true
        XCTAssertTrue(AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))).hideTabBar)
        settings.hideTabBar = false
        XCTAssertFalse(settings.hideTabBar)
    }

    func testReappearingChatsDoNotResetAnActiveSearchEditOrReorderToolbar() throws {
        let suite = "KyoGram.Tests.RootDock.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        for preference in [false, true] {
            settings.hideTabBar = preference
            for searching in [false, true] {
                for editing in [false, true] {
                    for reordering in [false, true] {
                        let override = settings.chatDockHiddenOnAppearance(isSearching: searching, isEditing: editing, isReordering: reordering)
                        XCTAssertEqual(override, searching || editing || reordering ? nil : preference)
                    }
                }
            }
        }
    }

    func testHiddenNavRemainsReachableWhenRestoringSettingsAndReturningToChats() throws {
        let suite = "KyoGram.Tests.RootDock.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertNil(settings.rootDockHiddenOverride(isChatsSelected: true))
        XCTAssertNil(settings.rootDockHiddenOverride(isChatsSelected: false))

        settings.hideTabBar = true
        // App starts on the restored Settings tab after switching accounts.
        let restored = AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: false), false)
        XCTAssertTrue(restored.hideTabBar)
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: true), true)
        // A shortcut later opens Settings again, with a way back.
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: false), false)
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: true), true)

        settings.hideTabBar = false
        XCTAssertNil(restored.rootDockHiddenOverride(isChatsSelected: false))
        XCTAssertNil(restored.rootDockHiddenOverride(isChatsSelected: true))
    }
}
