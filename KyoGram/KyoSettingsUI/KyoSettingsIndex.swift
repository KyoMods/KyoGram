import KyoSettings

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
        return Int32(self.group.rawValue + 10)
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
    static func <(lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }
}

enum KyoSettingsScreenEntry: Comparable {
    case hero(version: String?, contentSize: String)
    case search(String)
    case group(KyoSettingsGroup, card: Int32)
    case resultHeading(KyoSettingsGroup)
    case setting(KyoSettingsEntry)
    case noMatches

    var stableId: Int {
        switch self {
        case .hero: return -1
        case .search: return -2
        case .noMatches: return -3
        case let .group(group, _): return -10 - group.rawValue
        case let .resultHeading(group): return -100 - group.rawValue
        case let .setting(row): return row.stableId
        }
    }

    var section: Int32 {
        switch self {
        case .hero: return -2
        case .search: return -1
        case let .group(_, card): return card
        case let .resultHeading(group): return Int32(group.rawValue + 10)
        case let .setting(row): return row.section
        case .noMatches: return 100
        }
    }

    private var order: (Int, Int) {
        switch self {
        case .hero: return (-2, 0)
        case .search: return (-1, 0)
        case let .group(group, _): return (group.rawValue, -2)
        case let .resultHeading(group): return (group.rawValue, -1)
        case let .setting(row): return (row.group.rawValue, row.stableId)
        case .noMatches: return (Int.max, 0)
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.order < rhs.order }

    static func build(rows: [KyoSettingsEntry], query: String, group destination: KyoSettingsGroup?, version: String?, contentSize: String, language: KyoSettingsLanguage? = nil) -> [Self] {
        if let destination {
            return rows.filter { $0.group == destination }.sorted().map(Self.setting)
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
