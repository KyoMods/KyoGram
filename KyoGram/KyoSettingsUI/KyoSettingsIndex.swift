import KyoSettings

enum KyoSettingsDetailSection: Int, CaseIterable, Comparable {
    case appearanceThemes = 100
    case appearanceStyle = 101

    case privacyGhost = 200
    case privacyHistory = 201
    case privacySafety = 202

    case profilesMain = 300
    case tabsMain = 400
    case foldersMain = 500
    case chatListMain = 600

    case chatsTools = 700
    case chatsSwipe = 701
    case chatsBehavior = 702
    case chatsMenu = 703

    case mediaMusic = 800
    case mediaCameraAndVoice = 801
    case mediaStickers = 802

    case toolsBackground = 900
    case toolsTranslation = 901
    case toolsSystem = 902

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var group: KyoSettingsGroup {
        switch self {
        case .appearanceThemes, .appearanceStyle: return .appearance
        case .privacyGhost, .privacyHistory, .privacySafety: return .privacy
        case .profilesMain: return .profiles
        case .tabsMain: return .tabs
        case .foldersMain: return .folders
        case .chatListMain: return .chatList
        case .chatsTools, .chatsSwipe, .chatsBehavior, .chatsMenu: return .chats
        case .mediaMusic, .mediaCameraAndVoice, .mediaStickers: return .media
        case .toolsBackground, .toolsTranslation, .toolsSystem: return .tools
        }
    }

    var title: KyoSettingsLabel? {
        switch self {
        case .appearanceThemes: return .init("Settings.SectionThemesEffects", "THEMES & EFFECTS", "ТЕМЫ И ЭФФЕКТЫ")
        case .appearanceStyle: return .init("Settings.SectionInterfaceStyle", "INTERFACE STYLE", "СТИЛЬ ИНТЕРФЕЙСА")
        case .privacyGhost: return .init("Settings.SectionGhostActivity", "GHOST MODE & ACTIVITY", "РЕЖИМ ПРИЗРАКА И АКТИВНОСТЬ")
        case .privacyHistory: return .init("Settings.SectionLocalHistoryStats", "LOCAL HISTORY & STATS", "ЛОКАЛЬНАЯ ИСТОРИЯ И СТАТИСТИКА")
        case .privacySafety: return .init("Settings.SectionSafety", "SAFETY", "БЕЗОПАСНОСТЬ")
        case .profilesMain, .foldersMain: return nil
        case .tabsMain: return .init("Settings.SectionNavigationBar", "NAVIGATION BAR", "ПАНЕЛЬ НАВИГАЦИИ")
        case .chatListMain: return .init("Settings.SectionChatListStories", "CHAT LIST & STORIES", "СПИСОК ЧАТОВ И ИСТОРИИ")
        case .chatsTools: return .init("Settings.SectionAutomationSounds", "AUTOMATION & SOUNDS", "АВТОМАТИЗАЦИЯ И ЗВУКИ")
        case .chatsSwipe: return .init("Settings.SectionMessageSwipe", "MESSAGE SWIPE GESTURE", "СВАЙП ПО СООБЩЕНИЮ")
        case .chatsBehavior: return .init("Settings.SectionChatBehavior", "CHAT BEHAVIOR", "ПОВЕДЕНИЕ ЧАТОВ")
        case .chatsMenu: return .init("Settings.SectionMessageMenu", "MESSAGE CONTEXT MENU", "КОНТЕКСТНОЕ МЕНЮ СООБЩЕНИЯ")
        case .mediaMusic: return .init("Media.Music", "Music & Audio Player", "Музыка и аудиоплеер")
        case .mediaCameraAndVoice: return .init("Settings.SectionCameraGalleryVoice", "CAMERA, GALLERY & VOICE", "КАМЕРА, ГАЛЕРЕЯ И ГОЛОС")
        case .mediaStickers: return .init("Settings.SectionStickerSize", "STICKER SIZE", "РАЗМЕР СТИКЕРОВ")
        case .toolsBackground: return .init("Settings.SectionBackgroundNotifications", "BACKGROUND NOTIFICATIONS", "ФОНОВЫЕ УВЕДОМЛЕНИЯ")
        case .toolsTranslation: return .init("Settings.SectionTranslationProvider", "TRANSLATION PROVIDER", "СЕРВИС ПЕРЕВОДА")
        case .toolsSystem: return .init("Settings.SectionSystemArchives", "SYSTEM & ARCHIVES", "СИСТЕМА И АРХИВЫ")
        }
    }
}

enum KyoSettingsEntry: Comparable {
    case background(Bool)
    case backgroundDescription
    case extended(Bool)
    case extendedDescription
    case localTranscription(Bool)
    case localTranscriptionDescription
    case foldersAtBottom(Bool)
    case hideTabBar(Bool)
    case disableStorySwipe(Bool)
    case observedActivity(Bool)
    case observedActivityDescription
    case readDates(Bool)
    case readDatesDescription
    case activityPrivacy
    case chatOption(KyoChatOption, Bool)
    case localHistory(Bool)
    case localHistoryDescription
    case localHistoryLink
    case quickRepliesLink
    case autoReply
    case stickerSize(KyoStickerSize, Bool)
    case localArchivePreview
    case messageMenuOption(KyoMessageMenuOption, Bool)
    case localSendActivity
    case messageSwipeChoice(KyoMessageSwipeChoice, Bool)
    case translation(KyoTranslationProvider, Bool)
    case translationDescription
    case mediaSettings
    case appleMusicPlayerUI(Bool)
    case appleMusicLyricsEnabled(Bool)
    case appleMusicLyricsWordEmulation(Bool)
    case appleMusicAutoArtwork(Bool)
    case keepAudioInBackground(Bool)
    case fullScreenMusic(Bool)
    case chatListPreferences
    case profilePreferences
    case powerPreferences
    case botNotice(Bool)
    case classicAppearance(Bool)
    case disableNativeGlass(Bool)
    case showStoryRepost(Bool)
    case localFolders
    case previewCache
    case chatEffects
    case touchSounds
    case appearancePresets
    case localAppearanceThemes
    case appIcon

    var section: Int32 {
        return Int32(self.detailSection.rawValue)
    }

    var stableId: Int {
        switch self {
        case .background: return 1
        case .backgroundDescription: return 2
        case .extended: return 3
        case .extendedDescription: return 4
        case .localTranscription: return 5
        case .localTranscriptionDescription: return 6
        case .foldersAtBottom: return 7
        case .hideTabBar: return 8
        case .disableStorySwipe: return 9
        case .translation(.telegram, _): return 10
        case .translation(.google, _): return 11
        case .translation(.system, _): return 12
        case .translationDescription: return 13
        case .observedActivity: return 14
        case .observedActivityDescription: return 15
        case .readDates: return 16
        case .readDatesDescription: return 17
        case .mediaSettings: return 18
        case .activityPrivacy: return 180
        case .chatListPreferences: return 510
        case .profilePreferences: return 511
        case let .chatOption(option, _): return option.rawValue
        case .localHistory: return 519
        case .localHistoryDescription: return 520
        case .localHistoryLink: return 521
        case .powerPreferences: return 512
        case .botNotice: return 513
        case let .stickerSize(value, _): return value.rawValue
        case .classicAppearance: return 514
        case .disableNativeGlass: return 515
        case .showStoryRepost: return 516
        case .localArchivePreview: return 181
        case .localFolders: return 517
        case let .messageMenuOption(option, _): return option.rawValue
        case .quickRepliesLink: return 635
        case .autoReply: return 636
        case .appleMusicPlayerUI: return 660
        case .appleMusicLyricsEnabled: return 661
        case .appleMusicLyricsWordEmulation: return 662
        case .appleMusicAutoArtwork: return 663
        case .keepAudioInBackground: return 664
        case .fullScreenMusic: return 665
        case .localSendActivity: return 182
        case let .messageSwipeChoice(choice, _): return choice.rawValue
        case .previewCache: return 518
        case .chatEffects: return 540
        case .touchSounds: return 548
        case .appearancePresets: return 541
        case .localAppearanceThemes: return 546
        case .appIcon: return 549
        }
    }

    var sortOrder: (Int, Int, Int) {
        return (self.detailSection.rawValue, self.detailOrder, self.stableId)
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}

enum KyoSettingsScreenEntry: Comparable {
    case hero(version: String?, contentSize: String)
    case search(String)
    case group(KyoSettingsGroup, card: Int32)
    case resultHeading(KyoSettingsGroup)
    case sectionHeader(KyoSettingsDetailSection)
    case setting(KyoSettingsEntry)
    case noMatches

    var stableId: Int {
        switch self {
        case .hero: return -1
        case .search: return -2
        case .noMatches: return -3
        case let .group(group, _): return -10 - group.rawValue
        case let .resultHeading(group): return -100 - group.rawValue
        case let .sectionHeader(section): return -1000 - section.rawValue
        case let .setting(row): return row.stableId
        }
    }

    var section: Int32 {
        switch self {
        case .hero: return -2
        case .search: return -1
        case let .group(_, card): return card
        case let .resultHeading(group): return Int32((group.rawValue + 1) * 100 - 1)
        case let .sectionHeader(section): return Int32(section.rawValue)
        case let .setting(row): return row.section
        case .noMatches: return 2000
        }
    }

    private var order: (Int, Int, Int, Int) {
        switch self {
        case .hero: return (-2, 0, 0, 0)
        case .search: return (-1, 0, 0, 0)
        case let .group(group, _): return (group.rawValue, -2, 0, 0)
        case let .resultHeading(group): return (group.rawValue, -1, 0, 0)
        case let .sectionHeader(section): return (section.group.rawValue, section.rawValue, -1, 0)
        case let .setting(row): return (row.group.rawValue, row.detailSection.rawValue, row.detailOrder, row.stableId)
        case .noMatches: return (Int.max, 0, 0, 0)
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.order < rhs.order }

    static func build(rows: [KyoSettingsEntry], query: String, group destination: KyoSettingsGroup?, version: String?, contentSize: String, language: KyoSettingsLanguage? = nil) -> [Self] {
        if let destination {
            let sortedRows = rows.filter { $0.group == destination }.sorted()
            var entries: [Self] = []
            var seenSections = Set<KyoSettingsDetailSection>()
            for row in sortedRows {
                let detailSection = row.detailSection
                if seenSections.insert(detailSection).inserted, detailSection.title != nil {
                    entries.append(.sectionHeader(detailSection))
                }
                entries.append(.setting(row))
            }
            return entries
        }
        let search = KyoSettingsSearch(query)
        var entries: [Self] = []
        if search.isEmpty { entries.append(.hero(version: version, contentSize: contentSize)) }
        entries.append(.search(query))

        for group in KyoSettingsGroup.allCases {
            let groupRows = rows.filter { $0.group == group }.sorted()
            guard !groupRows.isEmpty else { continue }
            if search.isEmpty {
                let card: Int32 = group.rawValue <= KyoSettingsGroup.folders.rawValue ? 0 : 1
                entries.append(.group(group, card: card))
            } else {
                var ids = Set<Int>()
                for row in groupRows where !row.isFootnote {
                    let labels = [row.label, group.title] + [row.subtitle, row.footnote?.label, row.routeKeywords].compactMap { $0 } + row.routeLabels
                    if search.matches(labels, language: language) {
                        ids.insert(row.stableId)
                        if let footnote = row.footnote { ids.insert(footnote.stableId) }
                    }
                }
                guard !ids.isEmpty else { continue }
                entries.append(.resultHeading(group))
                entries += groupRows.filter { ids.contains($0.stableId) }.map(Self.setting)
            }
        }
        if !search.isEmpty && entries.count == 1 { entries.append(.noMatches) }
        return entries
    }
}
