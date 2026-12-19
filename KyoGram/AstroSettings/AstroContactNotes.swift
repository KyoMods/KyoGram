import Foundation

public struct AstroContactNotes {
    public static let characterLimit = 1024
    private let directory: URL?

    public init(directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("AstroContactNotes", isDirectory: true)) {
        self.directory = directory
    }

    private func accountDirectory(_ accountId: Int64) -> URL? {
        return self.directory?.appendingPathComponent(String(accountId), isDirectory: true)
    }

    private func noteFile(accountId: Int64, peerId: Int64) -> URL? {
        return self.accountDirectory(accountId)?.appendingPathComponent("\(peerId).txt", isDirectory: false)
    }

    public func note(accountId: Int64, peerId: Int64) -> String {
        guard let url = self.noteFile(accountId: accountId, peerId: peerId),
              let data = try? Data(contentsOf: url), data.count <= Self.characterLimit * 64 else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    @discardableResult
    public func save(_ value: String, accountId: Int64, peerId: Int64) -> Bool {
        guard let accountDirectory = self.accountDirectory(accountId),
              let file = self.noteFile(accountId: accountId, peerId: peerId),
              value.count <= Self.characterLimit else { return false }
        let data = Data(value.utf8)
        guard data.count <= Self.characterLimit * 64 else { return false }
        do {
            if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if FileManager.default.fileExists(atPath: file.path) {
                    try FileManager.default.removeItem(at: file)
                }
                return true
            }
            try FileManager.default.createDirectory(at: accountDirectory, withIntermediateDirectories: true)
            #if os(iOS)
            var directory = accountDirectory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: file, options: [.atomic])
            #endif
            return true
        } catch {
            return false
        }
    }

    public func clear(accountId: Int64) {
        if let directory = self.accountDirectory(accountId) {
            try? FileManager.default.removeItem(at: directory)
        }
    }
}
