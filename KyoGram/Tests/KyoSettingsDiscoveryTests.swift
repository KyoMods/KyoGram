import KyoSettings
import MergeLists
import XCTest

final class KyoSettingsDiscoveryTests: XCTestCase {
    func testSettingsLanguageUsesTheAppsLanguageTag() {
        XCTAssertEqual(KyoSettingsLanguage.resolvedCode(primary: "ru", base: "en"), "ru")
        XCTAssertEqual(KyoSettingsLanguage.resolvedCode(primary: "en", base: "ru"), "en")
        XCTAssertEqual(KyoSettingsLanguage.resolvedCode(primary: "custompack", base: "ru"), "ru")
        for code in ["ru", "ru-RU", "RU_ru"] {
            XCTAssertTrue(KyoSettingsLanguage(languageCode: code).isRussian)
            XCTAssertEqual(kyoSettingsTitle(languageCode: code), "Настройки KyoGram")
        }
        for code in ["en", "en-RU", "rust", ""] {
            XCTAssertFalse(KyoSettingsLanguage(languageCode: code).isRussian)
            XCTAssertEqual(kyoSettingsTitle(languageCode: code), "KyoGram Settings")
        }
    }

    private let fixture: [KyoSettingsEntry] = [
        .background(false), .backgroundDescription, .extended(true), .extendedDescription,
        .localTranscription(false), .localTranscriptionDescription, .foldersAtBottom(false),
        .hideTabBar(false), .disableStorySwipe(false), .observedActivity(false), .observedActivityDescription,
        .readDates(false), .readDatesDescription, .activityPrivacy, .localHistory(true), .localHistoryDescription,
        .localHistoryLink, .quickRepliesLink, .autoReply, .localArchivePreview, .localSendActivity,
        .translation(.telegram, true), .translation(.google, false), .translation(.system, false), .translationDescription,
        .mediaSettings, .appleMusicPlayerUI(false), .appleMusicLyricsEnabled(true), .appleMusicLyricsWordEmulation(true),
        .appleMusicAutoArtwork(true), .keepAudioInBackground(true), .fullScreenMusic(false),
        .chatListPreferences, .profilePreferences, .powerPreferences, .botNotice(true),
        .classicAppearance(true), .disableNativeGlass(false), .showStoryRepost(false), .localFolders,
        .previewCache, .chatEffects, .touchSounds, .appearancePresets, .localAppearanceThemes, .appIcon
    ] + KyoChatOption.allCases.map { .chatOption($0, false) }
      + KyoMessageSwipeChoice.allCases.map { .messageSwipeChoice($0, false) }
      + KyoMessageMenuOption.allCases.map { .messageMenuOption($0, false) }
      + KyoStickerSize.allCases.map { .stickerSize($0, false) }

    private func screen(_ query: String = "", _ group: KyoSettingsGroup? = nil, rows: [KyoSettingsEntry]? = nil) -> [KyoSettingsScreenEntry] {
        KyoSettingsScreenEntry.build(rows: rows ?? fixture, query: query, group: group, version: "1.2 (8)", contentSize: "L")
    }

    private func rowIDs(_ screen: [KyoSettingsScreenEntry]) -> [Int] {
        screen.compactMap { if case let .setting(row) = $0 { return row.stableId }; return nil }
    }

    func testEachSettingAppearsExactlyOnceAcrossTheCategoryPages() {
        let landing = screen()
        XCTAssertEqual(landing.count, 2 + KyoSettingsGroup.allCases.count)
        XCTAssertTrue(rowIDs(landing).isEmpty)
        var reached: [Int] = []
        for group in KyoSettingsGroup.allCases {
            XCTAssertFalse(group.subtitle.english.isEmpty)
            XCTAssertFalse(group.subtitle.russian.isEmpty)
            let entries = screen("", group)
            XCTAssertEqual(entries, entries.sorted())
            XCTAssertEqual(Set(entries.map(\.stableId)).count, entries.count)
            for entry in entries {
                switch entry {
                case .setting, .sectionHeader: break
                default: XCTFail("A detail page contains only section headers and settings, got \(entry)")
                }
            }
            reached += rowIDs(entries)
        }
        XCTAssertEqual(reached.sorted(), fixture.map(\.stableId).sorted())
        XCTAssertEqual(Set(reached).count, reached.count)
        // Music & Player controls appear first in Media, ahead of Camera/Gallery/Calls and Stickers.
        let mediaIDs = rowIDs(screen("", .media))
        XCTAssertEqual(Array(mediaIDs.prefix(6)), [660, 661, 662, 663, 664, 665])
        // Automation & Sounds (Auto-Responder, Quick Replies, Touch Sounds) appear first in Chats.
        let chatIDs = rowIDs(screen("", .chats))
        XCTAssertEqual(Array(chatIDs.prefix(3)), [636, 635, KyoSettingsEntry.touchSounds.stableId])
        XCTAssertTrue(rowIDs(screen("apple music")).contains(660))
        XCTAssertTrue(rowIDs(screen("караоке по словам")).contains(662))
        XCTAssertTrue(rowIDs(screen("тексты песен")).contains(661))
        XCTAssertTrue(rowIDs(screen("автопоиск обложек")).contains(663))
        XCTAssertTrue(rowIDs(screen("в фоне")).contains(664))
        XCTAssertTrue(rowIDs(screen("автоответчик")).contains(636))
        XCTAssertTrue(rowIDs(screen("звуки нажатий")).contains(KyoSettingsEntry.touchSounds.stableId))
        XCTAssertTrue(rowIDs(screen("", .appearance)).contains(541))
        XCTAssertTrue(rowIDs(screen("", .appearance)).contains(546))
        XCTAssertTrue(rowIDs(screen("", .appearance)).contains(KyoSettingsEntry.appIcon.stableId))
        XCTAssertEqual(rowIDs(screen("иконка приложения")), [KyoSettingsEntry.appIcon.stableId])
        XCTAssertEqual(rowIDs(screen("App Icon")), [KyoSettingsEntry.appIcon.stableId])
        XCTAssertEqual(rowIDs(screen("Темы KyoGram")), [546])
    }

    func testDirectDestinationsAndTabsRemainDiscoverable() {
        XCTAssertEqual(rowIDs(screen("", .profiles)), [KyoSettingsEntry.profilePreferences.stableId])
        XCTAssertEqual(rowIDs(screen("", .folders)), [KyoSettingsEntry.localFolders.stableId])
        XCTAssertEqual(rowIDs(screen("", .tabs)), [KyoSettingsEntry.foldersAtBottom(false).stableId, KyoSettingsEntry.hideTabBar(false).stableId])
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
        let language = KyoSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            translations[key] ?? english
        })
        let rows = KyoSettingsScreenEntry.build(rows: fixture, query: "reponses rapides", group: nil, version: nil, contentSize: "", language: language)
        XCTAssertEqual(rowIDs(rows), [635])
        let submenu = KyoSettingsScreenEntry.build(rows: fixture, query: "debit", group: nil, version: nil, contentSize: "", language: language)
        XCTAssertEqual(rowIDs(submenu), [18])
        let footnotes = KyoSettingsScreenEntry.build(rows: [.translation(.telegram, true), .translationDescription], query: "reponses rapides", group: nil, version: nil, contentSize: "", language: language)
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
            XCTAssertEqual(rowIDs(screen(query)), [KyoSettingsEntry.profilePreferences.stableId])
        }
        for query in ["статистика отправок", "message-sending statistics", "count days when i send"] {
            XCTAssertEqual(rowIDs(screen(query)), [KyoSettingsEntry.localSendActivity.stableId])
        }
        let translated = KyoSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            return key == "Profile.ShowPhotoDataCenter" ? "Centre de données de la photo" : english
        })
        let rows = KyoSettingsScreenEntry.build(rows: fixture, query: "centre de données", group: nil, version: nil, contentSize: "", language: translated)
        XCTAssertEqual(rowIDs(rows), [KyoSettingsEntry.profilePreferences.stableId])
    }

    func testEffectTitlesFindTheRealChatEffectsPage() {
        let expected = [KyoSettingsEntry.chatEffects.stableId]
        for query in ["снег и гирлянда", "плавное появление текста", "свечение вокруг сообщений",
                      "мини-аватары", "стеклянные текстовые сообщения", "slide in new message text",
                      "winter snow and string lights", "accent tint and blur"] {
            XCTAssertEqual(rowIDs(screen(query)), expected, query)
        }
        let localized = KyoSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            key == "ChatEffects.WinterSnowAndStringLights" ? "Neige et guirlande" : english
        })
        let rows = KyoSettingsScreenEntry.build(rows: fixture, query: "guirlande", group: nil, version: nil, contentSize: "", language: localized)
        XCTAssertEqual(rowIDs(rows), expected)
        XCTAssertTrue(rowIDs(screen("снег", rows: [.mediaSettings])).isEmpty)
    }

    func testProfileAndChatListControlTitlesFindTheirRealPages() {
        let profileId = KyoSettingsEntry.profilePreferences.stableId
        let chatListId = KyoSettingsEntry.chatListPreferences.stableId
        for label in KyoProfileOption.allCases.map(\.settingsLabel) + KyoProfileDecoration.allCases.map(\.settingsLabel) + [kyoProfileAliasPlaceholder, kyoProfileLocalAppearanceHeading] {
            for query in [label.russian, label.english] {
                XCTAssertTrue(rowIDs(screen(query)).contains(profileId), query)
            }
        }
        for option in KyoChatListOption.allCases {
            for query in [option.settingsLabel.russian, option.settingsLabel.english] {
                XCTAssertTrue(rowIDs(screen(query)).contains(chatListId), query)
            }
        }
        XCTAssertEqual(rowIDs(screen("обводка фото профиля")), [profileId])
        XCTAssertEqual(rowIDs(screen("текст сообщения в одну строку")), [chatListId])
        let translated = KyoSettingsLanguage(languageCode: "fr", resolve: { key, english, _, _ in
            if key == "Profile.GlassBehindProfileGifts" { return "Verre derrière les cadeaux" }
            if key == "ChatList.OneLineMessagePreviews" { return "Aperçus sur une ligne" }
            return english
        })
        for (query, expected) in [("verre derrière les cadeaux", profileId), ("aperçus sur une ligne", chatListId)] {
            let rows = KyoSettingsScreenEntry.build(rows: fixture, query: query, group: nil, version: nil, contentSize: "", language: translated)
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
        let rows: [KyoSettingsEntry] = [.translation(.telegram, true), .translationDescription, .localHistoryDescription]
        XCTAssertFalse(rowIDs(screen("translate ios", rows: rows)).contains(12))
        XCTAssertFalse(rowIDs(screen("128", rows: rows)).contains(520))
        XCTAssertFalse(rowIDs(screen("локальная история", rows: rows)).contains(521))
    }

    func testFilteringAndChangingPagesKeepTheNativeListDiffApplicable() {
        let pages = [screen(), screen("а"), screen("zzyy"), screen("quick"), screen("темы"), screen("", .appearance)] + KyoSettingsGroup.allCases.map { screen("", $0) }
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
        XCTAssertEqual(KyoSettingsSearch.versionLine(["CFBundleShortVersionString": " 13.5 ", "CFBundleVersion": "04"]), "13.5 (04)")
        XCTAssertEqual(KyoSettingsSearch.versionLine(["CFBundleShortVersionString": "1.0"]), "1.0")
        XCTAssertEqual(KyoSettingsSearch.versionLine(["CFBundleVersion": "9"]), "9")
        XCTAssertNil(KyoSettingsSearch.versionLine(["CFBundleVersion": "  "]))
        XCTAssertNil(KyoSettingsSearch.versionLine(nil))
    }
}
