import Foundation

public struct KyoLocalFolder: Codable, Equatable {
    public let id: UUID
    public var title: String
    public var peerIds: [Int64]
    public var requiresOwnerAuthentication: Bool

    public init(id: UUID = UUID(), title: String, peerIds: [Int64] = [], requiresOwnerAuthentication: Bool = false) {
        self.id = id
        self.title = title
        self.peerIds = peerIds
        self.requiresOwnerAuthentication = requiresOwnerAuthentication
    }
}

public enum KyoSmartFolder: String, CaseIterable {
    case unreadPrivate, mentions, awaitingReply

    public func matches(isPrivate: Bool, unread: Bool, mentioned: Bool, lastWasIncoming: Bool) -> Bool {
        switch self {
        case .unreadPrivate: return isPrivate && unread
        case .mentions: return mentioned
        case .awaitingReply: return isPrivate && lastWasIncoming
        }
    }
}

public struct KyoLocalFolders {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ accountId: Int64) -> String {
        return "KyoGram.localFolders.v1.\(accountId)"
    }

    public func folders(accountId: Int64) -> [KyoLocalFolder] {
        guard let data = self.defaults.data(forKey: self.key(accountId)),
              let entries = try? JSONDecoder().decode([KyoLocalFolder].self, from: data) else { return [] }
        return entries
    }

    public func write(_ folder: KyoLocalFolder, accountId: Int64) -> [KyoLocalFolder] {
        var entries = self.folders(accountId: accountId)
        var folder = folder
        folder.title = Self.title(folder.title)
        guard !folder.title.isEmpty else { return entries }
        var unique = Set<Int64>()
        folder.peerIds = Array(folder.peerIds.filter { unique.insert($0).inserted }.prefix(500))
        if let index = entries.firstIndex(where: { $0.id == folder.id }) {
            entries[index] = folder
        } else if entries.count < 50 {
            entries.append(folder)
        } else {
            return entries
        }
        self.persist(entries, accountId: accountId)
        return entries
    }

    public func remove(_ id: UUID, accountId: Int64) -> [KyoLocalFolder] {
        let entries = self.folders(accountId: accountId).filter { $0.id != id }
        self.persist(entries, accountId: accountId)
        return entries
    }

    private func persist(_ entries: [KyoLocalFolder], accountId: Int64) {
        if let data = try? JSONEncoder().encode(entries) {
            self.defaults.set(data, forKey: self.key(accountId))
        }
    }

    public static func accountChatKey(accountRecordId: Int64, peerId: Int64) -> String {
        return "\(accountRecordId):\(peerId)"
    }

    public static func title(_ text: String) -> String {
        let oneLine = text.components(separatedBy: .newlines).joined(separator: " ")
        return String(oneLine.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
    }
}
