import AstroSettings
import MergeLists
import XCTest

final class AstroSettingsDiscoveryTests: XCTestCase {
    func testSettingsLanguageUsesTheAppsLanguageTag() {
        XCTAssertEqual(AstroSettingsLanguage.resolvedCode(primary: "ru", base: "en"), "ru")
        XCTAssertEqual(AstroSettingsLanguage.resolvedCode(primary: "en", base: "ru"), "en")
        XCTAssertEqual(AstroSettingsLanguage.resolvedCode(primary: "custompack", base: "ru"), "ru")
        for code in ["ru", "ru-RU", "RU_ru"] {
            XCTAssertTrue(AstroSettingsLanguage(languageCode: code).isRussian)
            XCTAssertEqual(astroSettingsTitle(languageCode: code), "Настройки KyoGram")
        }
        for code in ["en", "en-RU", "rust", ""] {
            XCTAssertFalse(AstroSettingsLanguage(languageCode: code).isRussian)
            XCTAssertEqual(astroSettingsTitle(languageCode: code), "KyoGram Settings")
        }
    }

    private let fixture: [AstroSettingsEntry] = [
        .background(false), .backgroundDescription, .extended(true), .extendedDescription,
        .localTranscription(false), .localTranscriptionDescription, .foldersAtBottom(false),
        .hideTabBar(false), .disableStorySwipe(false), .observedActivity(false), .observedActivityDescription,
        .readDates(false), .readDatesDescription, .activityPrivacy, .localHistory(true), .localHistoryDescription,
        .localHistoryLink, .quickRepliesLink, .localArchivePreview, .localSendActivity,
        .translation(.telegram, true), .translation(.google, false), .translation(.system, false), .translationDescription,
        .mediaSettings, .chatListPreferences, .profilePreferences, .powerPreferences, .botNotice(true),
        .classicAppearance(true), .disableNativeGlass(false), .showStoryRepost(false), .localFolders,
        .previewCache, .chatEffects, .touchSounds, .appearancePresets, .localAppearanceThemes, .appIcon
    ] + AstroChatOption.allCases.map { .chatOption($0, false) }
      + AstroMessageSwipeChoice.allCases.map { .messageSwipeChoice($0, false) }
      + AstroMessageMenuOption.allCases.map { .messageMenuOption($0, false) }
      + AstroStickerSize.allCases.map { .stickerSize($0, false) }

    private func screen(_ query: String = "", _ group: AstroSettingsGroup? = nil, rows: [AstroSettingsEntry]? = nil) -> [AstroSettingsScreenEntry] {
        AstroSettingsScreenEntry.build(rows: rows ?? fixture, query: query, group: group, version: "1.2 (8)", contentSize: "L")
    }

    private func rowIDs(_ screen: [AstroSettingsScreenEntry]) -> [Int] {
        screen.compactMap { if case let .setting(row) = $0 { return row.stableId }; return nil }
    }

    func testEachSettingAppearsExactlyOnceAcrossTheCategoryPages() {
        let landing = screen()
        XCTAssertEqual(landing.count, 2 + AstroSettingsGroup.allCases.count)
        XCTAssertTrue(rowIDs(landing).isEmpty)
        var reached: [Int] = []
        for group in AstroSettingsGroup.allCases {
            let entries = screen("", group)
            XCTAssertEqual(entries, entries.sorted())
            XCTAssertEqual(Set(entries.map(\.stableId)).count, entries.count)
            XCTAssertEqual(entries.count, rowIDs(entries).count, "A detail page contains only settings, not the landing or other categories")
            reached += rowIDs(entries)
        }
        XCTAssertEqual(reached.sorted(), fixture.map(\.stableId).sorted())
        XCTAssertEqual(Set(reached).count, reached.count)
        XCTAssertTrue(rowIDs(screen("", .appearance)).contains(541))
        XCTAssertTrue(rowIDs(screen("", .appearance)).contains(546))
        XCTAssertTrue(rowIDs(screen("", .appearance)).contains(AstroSettingsEntry.appIcon.stableId))
        XCTAssertEqual(rowIDs(screen("иконка приложения")), [AstroSettingsEntry.appIcon.stableId])
        XCTAssertEqual(rowIDs(screen("App Icon")), [AstroSettingsEntry.appIcon.stableId])
        XCTAssertEqual(rowIDs(screen("Темы KyoGram")), [546])
    }

    func testDirectDestinationsAndTabsRemainDiscoverable() {
        XCTAssertEqual(rowIDs(screen("", .profiles)), [AstroSettingsEntry.profilePreferences.stableId])
        XCTAssertEqual(rowIDs(screen("", .folders)), [AstroSettingsEntry.localFolders.stableId])
        XCTAssertEqual(rowIDs(screen("", .tabs)), [AstroSettingsEntry.foldersAtBottom(false).stableId, AstroSettingsEntry.hideTabBar(false).stableId])
        XCTAssertTrue(screen("профили").contains(.resultHeading(.profiles)))
        XCTAssertTrue(screen("папки").contains(.resultHeading(.folders)))
        XCTAssertTrue(screen("вкладки").contains(.resultHeading(.tabs)))
    }

    func testSearchUsesDisplayedTitlesBothLanguagesAndAllTerms() {
        XCTAssertEqual(rowIDs(screen("  QUICK  replies ")), [635])
        XCTAssertEqual(rowIDs(screen("ОтВЕты быстры")), [635])
        XCTAssertEqual(rowIDs(screen("набор оформ")), [541])
        XCTAssertEqual(rowIDs(screen("7 дней")), [519, 520])
        XCTAssertTrue(rowIDs(screen("translate ios")).contains(12))
        XCTAssertEqual(screen("zzyy"), [.search("zzyy"), .noMatches])
        XCTAssertEqual(rowIDs(screen("  ")), [])
    }

    func testLocalizedSearchResolvesTheSameKeysUsedForDisplay() {
        let translations = ["Settings.QuickReplies": "Réponses rapides", "Settings.VideoMessageRecordingBitrate": "débit des messages vidéo"]
        let language = AstroSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            translations[key] ?? english
        })
        let rows = AstroSettingsScreenEntry.build(rows: fixture, query: "reponses rapides", group: nil, version: nil, contentSize: "", language: language)
        XCTAssertEqual(rowIDs(rows), [635])
        let submenu = AstroSettingsScreenEntry.build(rows: fixture, query: "debit", group: nil, version: nil, contentSize: "", language: language)
        XCTAssertEqual(rowIDs(submenu), [18])
        let footnotes = AstroSettingsScreenEntry.build(rows: [.translation(.telegram, true), .translationDescription], query: "reponses rapides", group: nil, version: nil, contentSize: "", language: language)
        XCTAssertEqual(footnotes, [.search("reponses rapides"), .noMatches])
    }

    func testSearchCanFindRealSubmenuDestinationsWithoutInventingRoutes() {
        for term in ["theme", "themes", "темы"] {
            XCTAssertEqual(rowIDs(screen(term)), [546])
        }
        for term in ["import", "export", "импорт", "экспорт"] {
            XCTAssertEqual(rowIDs(screen(term)), [541])
        }
        for term in ["bitrate", "битрейт"] {
            XCTAssertEqual(rowIDs(screen(term)), [18])
        }
        // Per-chat text size belongs to a chat's own menu, not this screen.
        XCTAssertEqual(screen("шрифт"), [.search("шрифт"), .noMatches])
    }

    func testTelegramIdPhotoDataCenterAndSendingStatisticsOpenTheirRealPages() {
        for query in ["telegram id", "дата-центр фото", "датацентр", "dc", "profile photo data center"] {
            XCTAssertEqual(rowIDs(screen(query)), [AstroSettingsEntry.profilePreferences.stableId])
        }
        for query in ["статистика отправок", "message-sending statistics", "count days when i send"] {
            XCTAssertEqual(rowIDs(screen(query)), [AstroSettingsEntry.localSendActivity.stableId])
        }
        let translated = AstroSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            return key == "Profile.ShowPhotoDataCenter" ? "Centre de données de la photo" : english
        })
        let rows = AstroSettingsScreenEntry.build(rows: fixture, query: "centre de données", group: nil, version: nil, contentSize: "", language: translated)
        XCTAssertEqual(rowIDs(rows), [AstroSettingsEntry.profilePreferences.stableId])
    }

    func testEffectTitlesFindTheRealChatEffectsPage() {
        let expected = [AstroSettingsEntry.chatEffects.stableId]
        for query in ["снег и гирлянда", "плавное появление текста", "свечение вокруг сообщений",
                      "мини-аватары", "стеклянные текстовые сообщения", "slide in new message text",
                      "winter snow and string lights", "accent tint and blur"] {
            XCTAssertEqual(rowIDs(screen(query)), expected, query)
        }
        let localized = AstroSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            key == "ChatEffects.WinterSnowAndStringLights" ? "Neige et guirlande" : english
        })
        let rows = AstroSettingsScreenEntry.build(rows: fixture, query: "guirlande", group: nil, version: nil, contentSize: "", language: localized)
        XCTAssertEqual(rowIDs(rows), expected)
        XCTAssertTrue(rowIDs(screen("снег", rows: [.mediaSettings])).isEmpty)
    }

    func testProfileAndChatListControlTitlesFindTheirRealPages() {
        let profileId = AstroSettingsEntry.profilePreferences.stableId
        let chatListId = AstroSettingsEntry.chatListPreferences.stableId
        for label in AstroProfileOption.allCases.map(\.settingsLabel) + AstroProfileDecoration.allCases.map(\.settingsLabel) + [astroProfileAliasPlaceholder, astroProfileLocalAppearanceHeading] {
            for query in [label.russian, label.english] {
                XCTAssertTrue(rowIDs(screen(query)).contains(profileId), query)
            }
        }
        for option in AstroChatListOption.allCases {
            for query in [option.settingsLabel.russian, option.settingsLabel.english] {
                XCTAssertTrue(rowIDs(screen(query)).contains(chatListId), query)
            }
        }
        XCTAssertEqual(rowIDs(screen("обводка фото профиля")), [profileId])
        XCTAssertEqual(rowIDs(screen("текст сообщения в одну строку")), [chatListId])
        let translated = AstroSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            if key == "Profile.GlassBehindProfileGifts" { return "Verre derrière les cadeaux" }
            if key == "ChatList.OneLineMessagePreviews" { return "Aperçus sur une ligne" }
            return english
        })
        for (query, expected) in [("verre derrière les cadeaux", profileId), ("aperçus sur une ligne", chatListId)] {
            let rows = AstroSettingsScreenEntry.build(rows: fixture, query: query, group: nil, version: nil, contentSize: "", language: translated)
            XCTAssertEqual(rowIDs(rows), [expected])
        }
    }

    func testEachGettableResultHasAnActionAndSharedFootnotesAreNotDuplicated() {
        for row in fixture where !row.isFootnote {
            for label in [row.label.russian, row.label.english] {
                let hits = screen(label)
                XCTAssertEqual(hits, hits.sorted())
                XCTAssertTrue(rowIDs(hits).contains(row.stableId))
                XCTAssertEqual(Set(hits.map(\.stableId)).count, hits.count)
            }
        }
        XCTAssertEqual(rowIDs(screen("перевод через")), [10, 11, 13])
    }

    func testSearchCannotResurrectUnavailableRowsOrOrphanFootnotes() {
        let rows: [AstroSettingsEntry] = [.translation(.telegram, true), .translationDescription, .localHistoryDescription]
        XCTAssertFalse(rowIDs(screen("translate ios", rows: rows)).contains(12))
        XCTAssertFalse(rowIDs(screen("128", rows: rows)).contains(520))
        XCTAssertFalse(rowIDs(screen("локальная история", rows: rows)).contains(521))
    }

    func testFilteringAndChangingPagesKeepTheNativeListDiffApplicable() {
        let pages = [screen(), screen("а"), screen("zzyy"), screen("quick"), screen("темы"), screen("", .appearance)] + AstroSettingsGroup.allCases.map { screen("", $0) }
        for left in pages {
            for right in pages {
                let (removed, inserted, updated) = mergeListsStableWithUpdates(leftList: left, rightList: right, isLess: { $0 < $1 }, isEqual: { $0 == $1 }, getId: { $0.stableId })
                var patched = left
                for index in removed.sorted(by: >) { patched.remove(at: index) }
                for (index, item, _) in inserted { patched.insert(item, at: index) }
                for (index, item, _) in updated { patched[index] = item }
                XCTAssertEqual(patched, right)
            }
        }
    }

    func testVersionUsesExactBundleValuesOrOmitsMissingParts() {
        XCTAssertEqual(AstroSettingsSearch.versionLine(["CFBundleShortVersionString": " 13.5 ", "CFBundleVersion": "04"]), "13.5 (04)")
        XCTAssertEqual(AstroSettingsSearch.versionLine(["CFBundleShortVersionString": "1.0"]), "1.0")
        XCTAssertEqual(AstroSettingsSearch.versionLine(["CFBundleVersion": "9"]), "9")
        XCTAssertNil(AstroSettingsSearch.versionLine(["CFBundleVersion": "  "]))
        XCTAssertNil(AstroSettingsSearch.versionLine(nil))
    }
}
