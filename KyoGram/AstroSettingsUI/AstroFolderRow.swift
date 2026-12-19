struct AstroFolderRow: Comparable {
    enum Info: Hashable {
        case localFolderGuidance
        case smartFolderGuidance
        case noMatchingChats
        case noRecentAccounts
        case accountHeading(Int64)
    }

    enum Kind: Equatable {
        case action(String, Bool)
        case info(Info)
        case name(String)
    }

    enum Identity: Hashable {
        case action(String)
        case info(Info)
        case name
    }

    let order: Int
    let title: String
    let kind: Kind

    // ItemList reuses existing nodes by stable ID. A position alone can turn
    // an editor or text node into an action node when a folder appears.
    var stableId: Identity {
        switch self.kind {
        case let .action(key, _): return .action(key)
        case let .info(info): return .info(info)
        case .name: return .name
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        return lhs.order < rhs.order
    }
}
