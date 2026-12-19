import Foundation

public struct AstroHistoryMessageKey: Codable, Equatable, Hashable {
    public let peerId: Int64
    public let messageId: Int32
    public let usesGlobalId: Bool

    public init(peerId: Int64, messageId: Int32, usesGlobalId: Bool) {
        self.peerId = peerId
        self.messageId = messageId
        self.usesGlobalId = usesGlobalId
    }
}

public struct AstroHistoryObservation: Equatable {
    public let key: AstroHistoryMessageKey
    public let chatTitle: String
    public let text: String
    public let revision: Int32

    public init(key: AstroHistoryMessageKey, chatTitle: String, text: String, revision: Int32) {
        self.key = key
        self.chatTitle = chatTitle
        self.text = text
        self.revision = revision
    }
}

public struct AstroHistoryEntry: Codable, Equatable {
    public enum Kind: String, Codable {
        case previousEdit
        case deleted
        case deletedByYou
    }

    public let id: UUID
    public let key: AstroHistoryMessageKey
    public let chatTitle: String
    public let text: String
    public let kind: Kind
    public let capturedAt: Date
}

/// Account record IDs are randomized per login. Never use a phone number or a UI name as a scope.
public final class AstroLocalMessageHistory {
    public static let shared = AstroLocalMessageHistory()
    public static let settingsDidChange = Notification.Name("AstroGram.localHistorySettingsChanged")

    private static let limit = 128
    private static let observationLimit = 200
    private static let retention: TimeInterval = 7 * 24 * 60 * 60
    private let defaults: UserDefaults
    private let directory: URL?
    private let queue = DispatchQueue(label: "AstroGram.localMessageHistory")
    private struct Observed {
        let message: AstroHistoryObservation
        let date: Date
    }

    private var observed: [Int64: [Observed]] = [:]

    public init(defaults: UserDefaults = .standard, directory: URL? = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("AstroMessageHistory", isDirectory: true)) {
        self.defaults = defaults
        self.directory = directory
    }

    private func key(_ accountId: Int64) -> String {
        return "AstroGram.archiveGeneration.\(accountId)"
    }

    public func activeGeneration(accountId: Int64) -> UUID? {
        return self.queue.sync { self.generation(accountId) }
    }

    public func isEnabled(accountId: Int64) -> Bool {
        return self.activeGeneration(accountId: accountId) != nil
    }

    private func accepts(accountId: Int64, expected: UUID?) -> Bool {
        guard let current = self.generation(accountId) else { return false }
        return expected == nil || expected == current
    }

    public func setEnabled(_ enabled: Bool, accountId: Int64) {
        let changed = self.queue.sync {
            let previous = self.generation(accountId)
            guard enabled != (previous != nil) else { return false }
            self.defaults.removeObject(forKey: self.key(accountId))
            self.observed.removeValue(forKey: accountId)
            if let previous, let url = self.file(accountId, previous) {
                try? FileManager.default.removeItem(at: url)
            }
            if enabled {
                self.defaults.set(UUID().uuidString, forKey: self.key(accountId))
            }
            return true
        }
        if changed {
            NotificationCenter.default.post(name: Self.settingsDidChange, object: nil, userInfo: ["accountId": accountId])
        }
    }

    public func observe(_ observations: [AstroHistoryObservation], accountId: Int64, generation expected: UUID? = nil, now: Date = Date()) {
        self.queue.async {
            guard self.accepts(accountId: accountId, expected: expected) else { return }
            var account = self.observed[accountId, default: []].filter { now.timeIntervalSince($0.date) <= Self.retention }
            var added: [AstroHistoryEntry] = []
            for item in observations {
                guard !item.text.isEmpty, item.text.utf8.count <= 16_384 else { continue }
                if let index = account.firstIndex(where: { $0.message.key == item.key }) {
                    let previous = account[index].message
                    guard item.revision >= previous.revision else { continue }
                    if item.revision == previous.revision, item.text == previous.text { continue }
                    account.remove(at: index)
                    if item.revision > previous.revision, item.text != previous.text {
                        added.append(self.entry(from: previous, kind: .previousEdit, date: now))
                    }
                }
                account.append(Observed(message: item, date: now))
            }
            self.observed[accountId] = Array(account.suffix(Self.observationLimit))
            if !added.isEmpty { self.save(self.read(accountId, now: now) + added, accountId: accountId, now: now) }
        }
    }

    public func deletionCandidates(keys: Set<AstroHistoryMessageKey>, globalIds: Set<Int32>, accountId: Int64, generation expected: UUID? = nil, now: Date = Date()) -> Set<AstroHistoryMessageKey> {
        return Set(self.deletionObservations(keys: keys, globalIds: globalIds, accountId: accountId, generation: expected, now: now).map(\.key))
    }

    /// Only previously shown snapshots are eligible. No new or old unseen message is fetched here.
    public func deletionObservations(keys: Set<AstroHistoryMessageKey>, globalIds: Set<Int32> = [], accountId: Int64, generation expected: UUID? = nil, now: Date = Date()) -> [AstroHistoryObservation] {
        return self.queue.sync {
            guard self.accepts(accountId: accountId, expected: expected) else { return [] }
            return self.observed[accountId, default: []].filter { observed in
                let key = observed.message.key
                return now.timeIntervalSince(observed.date) <= Self.retention
                    && (keys.contains(key) || (key.usesGlobalId && globalIds.contains(key.messageId)))
            }.map(\.message)
        }
    }

    public func markDeleted(keys: Set<AstroHistoryMessageKey>, globalIds: Set<Int32>, accountId: Int64, generation expected: UUID? = nil, now: Date = Date()) {
        self.recordDeletion(kind: .deleted, accountId: accountId, expected: expected, now: now) { observation in
            let key = observation.key
            return keys.contains(key) || (key.usesGlobalId && globalIds.contains(key.messageId))
        }
    }

    public func markDeletedByYou(validated: [AstroHistoryObservation], accountId: Int64, generation expected: UUID, now: Date = Date()) {
        self.recordDeletion(kind: .deletedByYou, accountId: accountId, expected: expected, now: now) { observation in
            // A refreshed or replaced visible version cannot acquire an outdated attribution.
            return validated.contains(observation)
        }
    }

    private func recordDeletion(kind: AstroHistoryEntry.Kind, accountId: Int64, expected: UUID?, now: Date, matching: @escaping (AstroHistoryObservation) -> Bool) {
        self.queue.async {
            guard self.accepts(accountId: accountId, expected: expected), var account = self.observed[accountId] else { return }
            account.removeAll { now.timeIntervalSince($0.date) > Self.retention }
            let removed = account.filter { matching($0.message) }
            account.removeAll { matching($0.message) }
            self.observed[accountId] = account
            guard !removed.isEmpty else { return }
            let added = removed.map { self.entry(from: $0.message, kind: kind, date: now) }
            self.save(self.read(accountId, now: now) + added, accountId: accountId, now: now)
        }
    }

    public func forgetChat(peerId: Int64, accountId: Int64, generation expected: UUID? = nil, now: Date = Date()) {
        self.forget(accountId: accountId, expected: expected, now: now) { $0.peerId == peerId }
    }

    public func forgetMessages(keys: Set<AstroHistoryMessageKey>, accountId: Int64, generation expected: UUID? = nil, now: Date = Date()) {
        self.forget(accountId: accountId, expected: expected, now: now) { keys.contains($0) }
    }

    private func forget(accountId: Int64, expected: UUID?, now: Date, matching: @escaping (AstroHistoryMessageKey) -> Bool) {
        self.queue.async {
            guard self.accepts(accountId: accountId, expected: expected) else { return }
            self.observed[accountId]?.removeAll { matching($0.message.key) }
            let (records, removedExpired) = self.readWithExpiry(accountId, now: now)
            let remaining = records.filter { !matching($0.key) }
            if removedExpired || remaining.count != records.count {
                self.save(remaining, accountId: accountId, now: now)
            }
        }
    }

    public func entries(accountId: Int64, generation expected: UUID? = nil, now: Date = Date()) -> [AstroHistoryEntry] {
        return self.queue.sync {
            guard self.accepts(accountId: accountId, expected: expected) else { return [] }
            let (records, removedExpired) = self.readWithExpiry(accountId, now: now)
            if removedExpired { self.save(records, accountId: accountId, now: now) }
            return Array(records.reversed())
        }
    }

    private func entry(from observed: AstroHistoryObservation, kind: AstroHistoryEntry.Kind, date: Date) -> AstroHistoryEntry {
        return AstroHistoryEntry(id: UUID(), key: observed.key, chatTitle: observed.chatTitle, text: observed.text, kind: kind, capturedAt: date)
    }

    private func generation(_ accountId: Int64) -> UUID? {
        return self.defaults.string(forKey: self.key(accountId)).flatMap(UUID.init(uuidString:))
    }

    private func file(_ accountId: Int64, _ generation: UUID) -> URL? {
        return self.directory?.appendingPathComponent("\(accountId)-\(generation.uuidString).json")
    }

    private func read(_ accountId: Int64, now: Date) -> [AstroHistoryEntry] {
        return self.readWithExpiry(accountId, now: now).0
    }

    private func readWithExpiry(_ accountId: Int64, now: Date) -> ([AstroHistoryEntry], Bool) {
        guard let generation = self.generation(accountId), let file = self.file(accountId, generation),
              let data = try? Data(contentsOf: file),
              let records = try? JSONDecoder().decode([AstroHistoryEntry].self, from: data) else { return ([], false) }
        let retained = records.filter { now.timeIntervalSince($0.capturedAt) <= Self.retention }
        return (retained, retained.count != records.count)
    }

    private func save(_ records: [AstroHistoryEntry], accountId: Int64, now: Date) {
        guard let generation = self.generation(accountId), let directory = self.directory,
              let file = self.file(accountId, generation) else { return }
        let retained = Array(records.filter { now.timeIntervalSince($0.capturedAt) <= Self.retention }.suffix(Self.limit))
        if retained.isEmpty {
            try? FileManager.default.removeItem(at: file)
            return
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(retained)
            #if os(iOS)
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: file, options: [.atomic])
            #endif
        } catch {
            // Never disclose message content, paths or account identifiers in logs.
        }
    }
}
