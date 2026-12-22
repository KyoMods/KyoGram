import Foundation

/// User-authored phrases are kept in a separate, device-only store and never sent automatically.
public struct AstroQuickReplies {
    public static let maxPhrases = 8
    public static let maxPhraseLength = 120
    private let storage: AstroContactNotes

    public init(directory: URL? = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("AstroQuickReplies", isDirectory: true)) {
        self.storage = AstroContactNotes(directory: directory)
    }

    public func editableText(accountId: Int64) -> String {
        return self.storage.note(accountId: accountId, peerId: 0)
    }

    public func phrases(accountId: Int64) -> [String] {
        return Self.normalizedPhrases(self.editableText(accountId: accountId)) ?? []
    }

    /// The selected bubble or album is only a way to open the current chat's composer.
    /// No source-message text is read, and a menu for a different chat cannot insert here.
    public static func permitsComposerInsertion<PeerID: Equatable>(messagePeerIds: [PeerID], chatPeerId: PeerID?) -> Bool {
        guard let chatPeerId, !messagePeerIds.isEmpty else { return false }
        return messagePeerIds.allSatisfy { $0 == chatPeerId }
    }

    /// Insert on the next line without synthesizing a blank line if the draft
    /// already has a line break. The caller still edits the structured draft.
    public static func textToAppend(_ text: String, after draft: String) -> String {
        guard !text.isEmpty, let last = draft.last, !last.isNewline else { return text }
        return "\n" + text
    }

    public static func normalizedPhrases(_ value: String) -> [String]? {
        var seen = Set<String>()
        let lines = value.split(whereSeparator: { $0.isNewline }).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty && seen.insert($0).inserted }
        guard lines.count <= Self.maxPhrases, lines.allSatisfy({ $0.count <= Self.maxPhraseLength }) else { return nil }
        return lines
    }

    @discardableResult
    public func save(_ value: String, accountId: Int64) -> Bool {
        guard let phrases = Self.normalizedPhrases(value) else { return false }
        return self.storage.save(phrases.joined(separator: "\n"), accountId: accountId, peerId: 0)
    }

    public func clear(accountId: Int64) {
        self.storage.clear(accountId: accountId)
    }
}
