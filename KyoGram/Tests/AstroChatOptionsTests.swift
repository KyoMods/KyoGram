import AstroSettings
import Foundation
import XCTest

final class AstroChatOptionsTests: XCTestCase {
    func testChannelSponsoredCardsDropQueuedContentAndAdvanceTheRenderRevision() {
        var presentation = AstroSponsoredCardPresentation()
        let visible = presentation.resolve(hidden: false, interval: nil, cards: ["fixed"], previousRevision: 7)
        XCTAssertEqual(visible.cards, ["fixed"])
        XCTAssertNil(visible.interval)
        XCTAssertEqual(visible.revision, 7)

        let hidden = presentation.resolve(hidden: true, interval: 3, cards: ["queued", "interleaved"], previousRevision: visible.revision)
        XCTAssertTrue(hidden.cards.isEmpty)
        XCTAssertNil(hidden.interval)
        XCTAssertEqual(hidden.revision, 8)
        let additionalQueued = presentation.resolve(hidden: true, interval: 2, cards: ["arrived after opt-out"], previousRevision: hidden.revision)
        XCTAssertTrue(additionalQueued.cards.isEmpty)
        XCTAssertEqual(additionalQueued.revision, 8)

        let restored = presentation.resolve(hidden: false, interval: 5, cards: ["currently available"], previousRevision: additionalQueued.revision)
        XCTAssertEqual(restored.cards, ["currently available"])
        XCTAssertEqual(restored.interval, 5)
        XCTAssertEqual(restored.revision, 9)
    }

    func testWideChannelPostKeepsEdgesSideControlAndSelectionInsideSafeColumn() {
        for width: CGFloat in [1, 320, 393, 820] {
            for sideControl in [false, true] {
                for selection: CGFloat in [0, 42] {
                    let inset: CGFloat = 5, padding: CGFloat = 12, avatar: CGFloat = 32
                    let content = AstroChatOptions.channelPostContentWidth(safeWidth: width, edgeInset: inset,
                        contentInsets: padding, avatarInset: avatar, selectionInset: selection,
                        deliveryInset: 0, hasSideControl: sideControl)
                    let reserved = 2 * inset + padding + avatar + selection + (sideControl ? 38 : 0)
                    XCTAssertEqual(content, max(0, width - reserved))
                    if content > 0 { XCTAssertEqual(content + reserved, width) }
                }
            }
        }
    }

    func testLiveChannelOptionOnlyNotifiesForActualChangesOnMatchingAccountAndOption() throws {
        let suite = "KyoGram.channel.test.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        let received = expectation(description: "one enable, one disable")
        received.expectedFulfillmentCount = 2
        received.assertForOverFulfill = true
        let observer = NotificationCenter.default.addObserver(forName: AstroChatOptions.optionDidChange, object: nil, queue: nil) { notification in
            if AstroChatOptions.changed(.hideSubscriberChannelButton, accountId: 42, in: notification) {
                received.fulfill()
            }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        options.set(.hideSubscriberChannelButton, enabled: true, accountId: 42)
        options.set(.hideSubscriberChannelButton, enabled: true, accountId: 42)
        options.set(.hideSubscriberChannelButton, enabled: true, accountId: 99)
        options.set(.wideChannelPosts, enabled: true, accountId: 42)
        options.set(.hideSubscriberChannelButton, enabled: false, accountId: 42)
        wait(for: [received], timeout: 1)
    }

    func testOpenHistoryRelayoutUsesTheSameSettingsWritesAsTheMenu() throws {
        let suite = "KyoGram.rowAppearance.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AstroChatOptions(defaults: defaults)
        var channel: [AstroChatOptions.HistoryRowAppearance] = []
        var direct: [AstroChatOptions.HistoryRowAppearance] = []
        let channelObserver = store.observeHistoryRowAppearance(accountId: 7, includeWideChannelPosts: true) { channel.append($0) }
        let directObserver = store.observeHistoryRowAppearance(accountId: 7, includeWideChannelPosts: false) { direct.append($0) }
        defer { [channelObserver, directObserver].forEach(NotificationCenter.default.removeObserver) }
        let stock = try XCTUnwrap(channel.first)
        XCTAssertEqual(channel, [stock]); XCTAssertEqual(direct, [stock])

        for flag: AstroChatOption in [.hideReactionChips, .hideStickerTimes, .timestampSeconds, .exactViewCounts] {
            let count = channel.count
            store.set(flag, enabled: true, accountId: 7)
            XCTAssertEqual(channel.count, count + 1)
            XCTAssertEqual(direct, channel)
            XCTAssertNotEqual(channel.last, stock)
            store.set(flag, enabled: true, accountId: 7)
            store.set(flag, enabled: false, accountId: 7)
            XCTAssertEqual(channel.count, count + 2)
            XCTAssertEqual(direct.last, stock); XCTAssertEqual(channel.last, stock)
        }
        let count = channel.count
        store.set(.wideChannelPosts, enabled: true, accountId: 7)
        XCTAssertEqual(direct.count, count); XCTAssertEqual(channel.count, count + 1)
        XCTAssertNotEqual(channel.last, direct.last)
        store.set(.wideChannelPosts, enabled: false, accountId: 7)
        store.setStickerSize(.large, accountId: 7)
        XCTAssertNotEqual(direct.last, stock)
        store.setStickerSize(.large, accountId: 7)
        store.setStickerSize(.regular, accountId: 7)
        XCTAssertEqual(channel.last, stock); XCTAssertEqual(direct.last, stock)
        store.set(.timestampSeconds, enabled: true, accountId: 99)
        store.setStickerSize(.large, accountId: 99)
        store.set(.confirmGIFs, enabled: true, accountId: 7)
        XCTAssertEqual(channel.count, count + 4); XCTAssertEqual(direct.count, count + 2)
    }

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

    func testTextJSONShowsOnlyEscapedBoundedText() throws {
        XCTAssertNil(AstroMessageMenuPreview.textJSON(""))
        let text = "a\"\n🪐" + String(repeating: "я", count: 210)
        let json = try XCTUnwrap(AstroMessageMenuPreview.textJSON(text))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: String])
        XCTAssertEqual(object, ["text": String(text.prefix(200)) + "…"])
    }

    func testJSONPreviewNeverSplitsOrRetainsAnOversizeComposedCharacter() throws {
        func sample(_ input: String) throws -> String {
            let json = try XCTUnwrap(AstroMessageMenuPreview.textJSON(input))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: String])
            return try XCTUnwrap(object["text"])
        }

        // Swift counts this entire decorated letter as one Character. It must not
        // inflate a short alert or leave loose combining marks at its boundary.
        let oversized = "e" + String(repeating: "\u{301}", count: 650)
        XCTAssertEqual(oversized.count, 1)
        XCTAssertEqual(try sample("hi " + oversized), "hi …")
        XCTAssertEqual(try sample(oversized), "…")

        // Exactly 1024 UTF-8 bytes ending at a composed-character boundary.
        let first = "a" + String(repeating: "\u{301}", count: 499)
        let family = "👨‍👩‍👧‍👦"
        let exact = first + family
        XCTAssertEqual(exact.utf8.count, 1024)
        XCTAssertEqual(try sample(exact), exact)
        XCTAssertEqual(try sample(exact + "!"), exact + "…")
        XCTAssertEqual(try sample("a" + exact), "a" + first + "…")
    }

    func testPollCountPreviewPreservesOrderAndDoesNotInventValues() {
        XCTAssertEqual(AstroMessageMenuPreview.visiblePollCountLines([
            ("First", 14), ("Not available", nil), ("No votes", 0), ("Last", 2)
        ]), ["First: 14", "No votes: 0", "Last: 2"])
        XCTAssertTrue(AstroMessageMenuPreview.visiblePollCountLines([("Unreported", nil)]).isEmpty)
    }

    func testPollPreviewMirrorsAlreadyVisiblePublicCountsOnly() {
        for isPublic in [false, true] {
            for hasVotes in [false, true] {
                for closed in [false, true] {
                    for hidden in [false, true] {
                        for creator in [false, true] {
                            for selected in [false, true] {
                                let actual = AstroMessageMenuPreview.canShowPollCounts(isPublic: isPublic, hasVotes: hasVotes, isClosed: closed, hiddenUntilClose: hidden, isCreator: creator, hasVisibleSelectedCount: selected)
                                if !isPublic || !hasVotes {
                                    XCTAssertFalse(actual)
                                } else if closed {
                                    XCTAssertTrue(actual)
                                } else if hidden {
                                    XCTAssertFalse(actual)
                                } else {
                                    XCTAssertEqual(actual, creator || selected)
                                }
                            }
                        }
                    }
                }
            }
        }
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
