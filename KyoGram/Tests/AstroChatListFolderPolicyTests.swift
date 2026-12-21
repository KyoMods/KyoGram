import AstroSettings
import Foundation
import XCTest

final class AstroChatListFolderPolicyTests: XCTestCase {
    private let all = AstroChatListPreferences.allChatsId

    func testInitialRestoreWaitsForKnownFolderLimitsAndRunsOnce() {
        var restore = AstroChatListInitialFolderRestore()
        XCTAssertFalse(restore.take(accountStatusKnown: false))
        XCTAssertFalse(restore.take(accountStatusKnown: false))
        XCTAssertTrue(restore.take(accountStatusKnown: true))
        XCTAssertFalse(restore.take(accountStatusKnown: true))
    }

    func testDeliberateSelectionPreventsDelayedStartupRestore() {
        var restore = AstroChatListInitialFolderRestore()
        XCTAssertFalse(restore.take(accountStatusKnown: false))
        restore.recordDeliberateSelection()
        XCTAssertFalse(restore.take(accountStatusKnown: true))
    }

    func testAllChatsCanOnlyBeHiddenWhenACustomFolderIsUnlocked() {
        for (ordered, limit) in [([all], 2), ([all, 12, 31], 0), ([all, 12, 31], -1)] {
            let policy = AstroChatListFolderPolicy(ordered: ordered, accessibleCustomCount: limit, wantsHiddenAllChats: true)
            XCTAssertFalse(policy.hidesAllChats)
            XCTAssertEqual(policy.selectable, [all])
        }
    }

    func testHidingKeepsOnlyUnlockedChoicesAndPreservesOrderedFallback() {
        let policy = AstroChatListFolderPolicy(ordered: [12, all, 31, 40], accessibleCustomCount: 2, wantsHiddenAllChats: true)
        XCTAssertTrue(policy.hidesAllChats)
        XCTAssertEqual(policy.selectable, [12, 31])
        XCTAssertEqual(policy.preferredSelection(current: all, previouslyOrdered: [12, all, 31, 40], remembered: nil), 12)
        XCTAssertEqual(policy.preferredSelection(current: nil, previouslyOrdered: [], remembered: 31), 31)
        XCTAssertEqual(policy.preferredSelection(current: nil, previouslyOrdered: [], remembered: 40), 12)
    }

    func testCurrentFolderWinsAndRemovedFolderFallsBackToUnlockedNeighbor() {
        let policy = AstroChatListFolderPolicy(ordered: [all, 12, 31], accessibleCustomCount: nil, wantsHiddenAllChats: true)
        XCTAssertEqual(policy.preferredSelection(current: 31, previouslyOrdered: [], remembered: 12), 31)
        XCTAssertEqual(policy.preferredSelection(current: 18, previouslyOrdered: [all, 12, 18, 31], remembered: nil), 12)
        XCTAssertEqual(policy.preferredSelection(current: 6, previouslyOrdered: [all, 6, 12, 31], remembered: nil), 12)
    }

    func testDisabledHidingDoesNotRemoveAllChatsAndRememberingIsPerAccount() throws {
        let name = "KyoFolderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = AstroChatListPreferences(defaults: defaults)
        let policy = AstroChatListFolderPolicy(ordered: [12, all, 31], accessibleCustomCount: 1, wantsHiddenAllChats: false)
        XCTAssertFalse(policy.hidesAllChats)
        XCTAssertEqual(policy.selectable, [12, all])
        preferences[.rememberFolder] = true
        preferences.rememberSelection(all, accountId: 7)
        preferences.rememberSelection(12, accountId: 42)
        XCTAssertEqual(policy.preferredSelection(current: nil, previouslyOrdered: [], remembered: preferences.rememberedSelection(accountId: 7)), all)
        XCTAssertEqual(policy.preferredSelection(current: nil, previouslyOrdered: [], remembered: preferences.rememberedSelection(accountId: 42)), 12)
        preferences[.rememberFolder] = false
        XCTAssertNil(preferences.rememberedSelection(accountId: 7))
    }
}
