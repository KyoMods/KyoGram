import AstroSettings
import Foundation
import XCTest

final class AstroChatListFolderPolicyTests: XCTestCase {
    private let all = AstroChatListPreferences.allChatsId

    func testCompactFolderTabsKeepDistinctFullNamesForAccessibility() {
        let first = AstroChatListFolderTitle("Прошивки Android", compact: true)
        let second = AstroChatListFolderTitle("Прошивки Samsung", compact: true)
        XCTAssertEqual(first.displayText, "Прошивки …")
        XCTAssertEqual(first.displayText, second.displayText)
        XCTAssertEqual(first.accessibilityLabel, "Прошивки Android")
        XCTAssertEqual(second.accessibilityLabel, "Прошивки Samsung")
    }

    func testCompactFolderKeepsOnlyWholeVisibleEntitiesInUTF16() {
        let title = "A👩🏿‍🚀B🎮C"
        let end = "A👩🏿‍🚀".utf16.count
        let label = AstroChatListFolderTitle(title, compact: true, maxCharacters: 3)
        XCTAssertEqual(label.displayText, "A👩🏿‍🚀…")
        let ranges = [1 ..< end, 1 ..< (end + 1), end ..< (end + 1), end ..< end, (end + 1) ..< (end + 3)]
        XCTAssertEqual(label.visibleEntities(ranges, range: \.self), [1 ..< end])
        for full in [AstroChatListFolderTitle(title, compact: false),
                     AstroChatListFolderTitle(title, compact: true, maxCharacters: title.count)] {
            XCTAssertEqual(full.displayText, title)
            XCTAssertEqual(full.visibleEntities(ranges, range: \.self), ranges)
        }
    }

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

    func testCompactPreviewFlattensRichTextWithoutShiftingAttributes() throws {
        let marker = NSAttributedString.Key("preview.marker")
        let prefix = "A👩🏿‍🚀\r\n\u{2028}"
        let suffix = "B\u{2029}C"
        let text = NSMutableAttributedString(string: prefix + suffix)
        let emojiRange = NSRange(location: 1, length: "👩🏿‍🚀".utf16.count)
        let spoilerRange = NSRange(location: prefix.utf16.count, length: suffix.utf16.count)
        text.addAttribute(marker, value: "emoji", range: emojiRange)
        text.addAttribute(marker, value: "spoiler", range: spoilerRange)
        let folded = try XCTUnwrap(AstroChatListRowSizing.singleLinePreview(text))
        XCTAssertEqual(folded.string, "A👩🏿‍🚀   B C")
        XCTAssertEqual(folded.length, text.length)
        for offset in 0 ..< text.length {
            XCTAssertEqual(folded.attribute(marker, at: offset, effectiveRange: nil) as? String,
                           text.attribute(marker, at: offset, effectiveRange: nil) as? String)
        }
        XCTAssertEqual(text.string, prefix + suffix)
        let plain = NSAttributedString(string: "unchanged")
        XCTAssertTrue(AstroChatListRowSizing.singleLinePreview(plain) === plain)
        XCTAssertNil(AstroChatListRowSizing.singleLinePreview(nil))
    }

    func testReadingRowsMeasureOnlyTheirRenderedContentAndPreserveAvatar() {
        func row(_ previewBottom: CGFloat) -> CGFloat {
            AstroChatListRowSizing.adaptiveBody(contentBottom: previewBottom, headingBottom: 30, avatarDiameter: 47, verticalPadding: 6, badgeHeight: 0, actionBottom: 0).height
        }
        XCTAssertEqual(row(42), 59) // compact avatar sets the minimum, not a reserved third line
        XCTAssertEqual(row(61), 67)
        XCTAssertEqual(row(80), 86)
        XCTAssertEqual(AstroChatListRowSizing.previewLines(singleLine: true, expanded: true, nativeAllowsSecondLine: true), 1)
        XCTAssertEqual(AstroChatListRowSizing.previewLines(singleLine: false, expanded: true, nativeAllowsSecondLine: false), 3)
    }

    func testReadingRowsReserveOnlyTheRealBadgeOrButtonBounds() {
        func layout(content: CGFloat, badge: CGFloat, action: CGFloat) -> AstroChatListRowSizing.AdaptiveBody {
            AstroChatListRowSizing.adaptiveBody(contentBottom: content, headingBottom: 34, avatarDiameter: 47, verticalPadding: 6, badgeHeight: badge, actionBottom: action)
        }
        let unread = layout(content: 45, badge: 20, action: 0)
        XCTAssertEqual(unread.badgeBottom, 56)
        XCTAssertEqual(unread.height, 62)
        let longPreview = layout(content: 85, badge: 20, action: 0)
        XCTAssertEqual(longPreview.badgeBottom, 83)
        XCTAssertEqual(longPreview.height, 91)
        let bot = layout(content: 45, badge: 0, action: 67)
        XCTAssertNil(bot.badgeBottom)
        XCTAssertEqual(bot.height, 73)
    }
}
