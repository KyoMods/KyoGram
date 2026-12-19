import AstroSettings

enum AstroSettingsEntry: Comparable {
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
    case chatOption(AstroChatOption, Bool)
    case localHistory(Bool)
    case localHistoryDescription
    case localHistoryLink
    case quickRepliesLink
    case stickerSize(AstroStickerSize, Bool)
    case localArchivePreview
    case messageMenuOption(AstroMessageMenuOption, Bool)
    case localSendActivity
    case messageSwipeChoice(AstroMessageSwipeChoice, Bool)
    case translation(AstroTranslationProvider, Bool)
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
        case .localSendActivity: return 182
        case let .messageSwipeChoice(choice, _): return choice.rawValue
        case .previewCache: return 518
        case .chatEffects: return 540
        case .touchSounds: return 548
        case .appearancePresets: return 541
        case .localAppearanceThemes: return 546
        }
    }
    static func <(lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }
}

enum AstroSettingsScreenEntry: Comparable {
    case hero(version: String?, contentSize: String)
    case search(String)
    case group(AstroSettingsGroup, expanded: Bool, card: Int32)
    case resultHeading(AstroSettingsGroup)
    case setting(AstroSettingsEntry)
    case noMatches

    var stableId: Int {
        switch self {
        case .hero: return -1
        case .search: return -2
        case .noMatches: return -3
        case let .group(group, _, _): return -10 - group.rawValue
        case let .resultHeading(group): return -100 - group.rawValue
        case let .setting(row): return row.stableId
        }
    }

    var section: Int32 {
        switch self {
        case .hero: return -2
        case .search: return -1
        case let .group(_, _, card): return card
        case let .resultHeading(group): return Int32(group.rawValue + 10)
        case let .setting(row): return row.section
        case .noMatches: return 100
        }
    }

    private var order: (Int, Int) {
        switch self {
        case .hero: return (-2, 0)
        case .search: return (-1, 0)
        case let .group(group, _, _): return (group.rawValue, -2)
        case let .resultHeading(group): return (group.rawValue, -1)
        case let .setting(row): return (row.group.rawValue, row.stableId)
        case .noMatches: return (Int.max, 0)
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.order < rhs.order }

    static func build(rows: [AstroSettingsEntry], query: String, expanded: AstroSettingsGroup?, version: String?, contentSize: String) -> [Self] {
        let search = AstroSettingsSearch(query)
        var entries: [Self] = []
        if search.isEmpty { entries.append(.hero(version: version, contentSize: contentSize)) }
        entries.append(.search(query))

        for group in AstroSettingsGroup.allCases {
            let groupRows = rows.filter { $0.group == group }.sorted()
            guard !groupRows.isEmpty else { continue }
            if search.isEmpty {
                // Compact cards when closed; give an open category its own card.
                let card: Int32
                if expanded == group { card = Int32(group.rawValue + 10) }
                else {
                    let afterOpen = expanded.map { group.rawValue > $0.rawValue } ?? false
                    card = (group.rawValue < 3 ? 0 : 2) + (afterOpen ? 1 : 0)
                }
                entries.append(.group(group, expanded: expanded == group, card: card))
                if expanded == group { entries += groupRows.map(Self.setting) }
            } else {
                var ids = Set<Int>()
                for row in groupRows where !row.isFootnote {
                    let labels = [row.label, group.title] + [row.subtitle, row.footnote?.label, row.routeKeywords].compactMap { $0 }
                    if search.matches(labels) {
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
