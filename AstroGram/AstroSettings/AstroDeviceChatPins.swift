import Foundation

/// Account-record scoped chat IDs only. Never uses the server-pinned chat list.
public final class AstroDeviceChatPins {
    public static let shared = AstroDeviceChatPins()
    public static let changed = Notification.Name("AstroGram.deviceChatPinsChanged")
    public static let limit = 32
    private let directory: URL?
    private let queue = DispatchQueue(label: "AstroGram.deviceChatPins")
    private var signedOut = Set<Int64>()

    public enum Result: Equatable {
        case saved
        case limitReached
        case unavailable
    }

    public init(directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("AstroDeviceChatPins", isDirectory: true)) {
        self.directory = directory
    }

    public func peerIds(accountId: Int64) -> [Int64] {
        return self.queue.sync {
            guard !self.signedOut.contains(accountId) else { return [] }
            return self.read(accountId)
        }
    }

    @discardableResult
    public func setPinned(_ pinned: Bool, peerId: Int64, accountId: Int64) -> Result {
        let (result, updated): (Result, Bool) = self.queue.sync {
            guard !self.signedOut.contains(accountId), peerId != 0 else { return (.unavailable, false) }
            var references = self.read(accountId)
            if pinned {
                guard !references.contains(peerId) else { return (.saved, false) }
                guard references.count < Self.limit else { return (.limitReached, false) }
                references.insert(peerId, at: 0)
            } else {
                guard references.contains(peerId) else { return (.saved, false) }
                references.removeAll { $0 == peerId }
            }
            return self.write(references, accountId: accountId) ? (.saved, true) : (.unavailable, false)
        }
        if updated { self.notify(accountId) }
        return result
    }

    @discardableResult
    public func clear(accountId: Int64, logout: Bool = false) -> Bool {
        let result = self.queue.sync {
            if logout {
                self.signedOut.insert(accountId)
            } else if self.signedOut.contains(accountId) {
                return false
            }
            return self.write([], accountId: accountId)
        }
        if result || logout { self.notify(accountId) }
        return result
    }

    /// Earlier references are displayed higher. The input may contain stale IDs or server pins.
    public static func displayOrder(references: [Int64], eligible: Set<Int64>, serverPinned: Set<Int64>) -> [Int64] {
        var seen = Set<Int64>()
        return references.filter { eligible.contains($0) && !serverPinned.contains($0) && seen.insert($0).inserted }
    }

    private func notify(_ accountId: Int64) {
        NotificationCenter.default.post(name: Self.changed, object: nil, userInfo: ["accountId": accountId])
    }

    private func file(_ accountId: Int64) -> URL? {
        return self.directory?.appendingPathComponent("\(accountId).json")
    }

    private func read(_ accountId: Int64) -> [Int64] {
        guard let file = self.file(accountId), let data = try? Data(contentsOf: file), data.count <= 2048,
              let references = try? JSONDecoder().decode([Int64].self, from: data),
              references.count <= Self.limit, references.allSatisfy({ $0 != 0 }), Set(references).count == references.count else {
            return []
        }
        return references
    }

    private func write(_ references: [Int64], accountId: Int64) -> Bool {
        guard let directory = self.directory, let file = self.file(accountId) else { return false }
        do {
            if references.isEmpty {
                if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
                return true
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(references)
            #if os(iOS)
            var noBackupDirectory = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try noBackupDirectory.setResourceValues(values)
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: file, options: [.atomic])
            #endif
            return true
        } catch {
            return false
        }
    }
}
