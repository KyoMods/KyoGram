import Foundation

/// A pending direct insertion, expressed in UITextInput's UTF-16 offsets. Never retain a copy of the draft.
struct KyoTypedCharacterInsertion {
    private let replacement: String
    private let before: Int
    private let inserted: NSRange

    init?(replacement: String, range: NSRange, selection: NSRange, oldLength: Int) {
        guard range == selection, range.length == 0, range.location >= 0, range.location <= oldLength,
              oldLength < Int.max - 16 else { return nil }
        let length = replacement.utf16.prefix(17).count
        guard (1...16).contains(length), replacement.count == 1,
              !replacement.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) || $0 == "\u{fffc}" }),
              !replacement.unicodeScalars.allSatisfy({ CharacterSet.controlCharacters.contains($0) }) else { return nil }
        self.before = oldLength
        self.replacement = replacement
        self.inserted = NSRange(location: range.location, length: length)
    }

    func committedRange(in text: NSString) -> NSRange? {
        guard text.length == self.before + self.inserted.length,
              text.rangeOfComposedCharacterSequence(at: self.inserted.location) == self.inserted,
              (text.substring(with: self.inserted) as NSString).isEqual(to: self.replacement) else { return nil }
        return self.inserted
    }
}
