import Foundation

/// A small, local interchange format: UTF-8 text or our own single-file ZIP.
/// ZIP archives are parsed in memory, never extracted to a directory.
public enum KyoChatArchive {
    public static let maxTextBytes = 64 * 1024
    public static let maxSelectedMessages = 20
    public static let maxFileBytes = maxTextBytes + 256
    public static let zipFilename = "KyoGram-message.zip"
    // This v1 entry name is part of the interchange format, not a display label.
    private static let member = Data("kyogram-message.txt".utf8)
    private static let date: UInt16 = 0x21 // 1980-01-01 per the DOS ZIP header.

    public enum Failure: Error, Equatable {
        case size
        case text
        case unsupportedArchive
    }

    public struct MessageText {
        public let text: String
        public let sentAt: Date

        public init(text: String, sentAt: Date) {
            self.text = text
            self.sentAt = sentAt
        }
    }

    /// The caller performs access and rights checks before handing this method
    /// any content. This format deliberately carries no peer IDs or attachments.
    public static func exportMessages(_ messages: [MessageText]) throws -> Data {
        guard !messages.isEmpty && messages.count <= self.maxSelectedMessages else {
            throw Failure.size
        }
        let formatter = ISO8601DateFormatter()
        var data = Data((messages.count == 1 ? "KyoGram message export\n" : "KyoGram selected messages export\n").utf8)
        for (index, message) in messages.enumerated() {
            guard message.text.utf8.count <= self.maxTextBytes,
                  !message.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw Failure.text
            }
            let timestamp = formatter.string(from: message.sentAt)
            let prefix = index == 0 ? "" : "\n"
            let entry = Data("\(prefix)Sent: \(timestamp)\n\n\(message.text)\n".utf8)
            guard entry.count <= self.maxTextBytes - data.count else { throw Failure.size }
            data.append(entry)
        }
        _ = try self.validatedText(data)
        return self.storedZIP(data)
    }

    public static func exportMessage(_ message: String, sentAt: Date) throws -> Data {
        return try self.exportMessages([MessageText(text: message, sentAt: sentAt)])
    }

    public static func importTXT(_ data: Data) throws -> String {
        return try self.validatedText(data)
    }

    public static func importOwnZIP(_ data: Data) throws -> String {
        guard data.count <= self.maxFileBytes else { throw Failure.size }
        // The local header has fixed size, a fixed entry name and a 32-bit
        // uncompressed size field. Don't trust the reported size beyond bounds.
        guard data.count >= 30 + self.member.count, data.prefix(4) == Data([0x50, 0x4b, 0x03, 0x04]) else {
            throw Failure.unsupportedArchive
        }
        let count = data.dropFirst(22).prefix(4).enumerated().reduce(0) { partial, item in
            return partial | (Int(item.element) << (item.offset * 8))
        }
        guard count > 0 && count <= self.maxTextBytes else { throw Failure.size }
        let start = 30 + self.member.count
        let end = start + count
        guard end <= data.count else { throw Failure.unsupportedArchive }
        let content = Data(data.dropFirst(start).prefix(count))
        // Recreate the only supported structure byte for byte. This validates
        // its filename, checksum, directory, entry type and offsets, and rejects
        // extra entries, compressed/encrypted payloads and trailing data.
        guard self.storedZIP(content) == data else { throw Failure.unsupportedArchive }
        return try self.validatedText(content)
    }

    private static func validatedText(_ data: Data) throws -> String {
        guard !data.isEmpty, data.count <= self.maxTextBytes else { throw Failure.size }
        guard let text = String(data: data, encoding: .utf8),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              text.unicodeScalars.allSatisfy({ scalar in
                  let value = scalar.value
                  let isBidiControl = (0x202a ... 0x202e).contains(value) || (0x2066 ... 0x2069).contains(value)
                  return !isBidiControl && ([UInt32(9), 10, 13].contains(value) || (value >= 32 && !(0x7f ... 0x9f).contains(value)))
              }) else {
            throw Failure.text
        }
        return text
    }

    private static func storedZIP(_ data: Data) -> Data {
        let size = UInt32(data.count)
        let filenameSize = UInt16(self.member.count)
        let checksum = self.crc32(data)
        var archive = Data()
        archive.kyoAppend(UInt32(0x04034b50))
        archive.kyoAppend(UInt16(20)) // extraction version
        archive.kyoAppend(UInt16(0)) // flags
        archive.kyoAppend(UInt16(0)) // store, no compression
        archive.kyoAppend(UInt16(0)) // time
        archive.kyoAppend(self.date)
        archive.kyoAppend(checksum)
        archive.kyoAppend(size)
        archive.kyoAppend(size)
        archive.kyoAppend(filenameSize)
        archive.kyoAppend(UInt16(0)) // extra field
        archive.append(self.member)
        archive.append(data)

        let directoryStart = UInt32(archive.count)
        archive.kyoAppend(UInt32(0x02014b50))
        archive.kyoAppend(UInt16(20)) // made by MS-DOS, no external UNIX mode
        archive.kyoAppend(UInt16(20))
        archive.kyoAppend(UInt16(0))
        archive.kyoAppend(UInt16(0))
        archive.kyoAppend(UInt16(0))
        archive.kyoAppend(self.date)
        archive.kyoAppend(checksum)
        archive.kyoAppend(size)
        archive.kyoAppend(size)
        archive.kyoAppend(filenameSize)
        archive.kyoAppend(UInt16(0)) // extra field
        archive.kyoAppend(UInt16(0)) // comment
        archive.kyoAppend(UInt16(0)) // disk
        archive.kyoAppend(UInt16(0)) // internal attributes
        archive.kyoAppend(UInt32(0)) // external attributes
        archive.kyoAppend(UInt32(0)) // start of local header
        archive.append(self.member)

        let directorySize = UInt32(archive.count) - directoryStart
        archive.kyoAppend(UInt32(0x06054b50))
        archive.kyoAppend(UInt16(0)) // disk
        archive.kyoAppend(UInt16(0)) // directory disk
        archive.kyoAppend(UInt16(1)) // entries on this disk
        archive.kyoAppend(UInt16(1)) // total entries
        archive.kyoAppend(directorySize)
        archive.kyoAppend(directoryStart)
        archive.kyoAppend(UInt16(0)) // comment
        return archive
    }

    /// ZIP's standard non-security checksum, only for format integrity.
    private static func crc32(_ data: Data) -> UInt32 {
        var result = UInt32.max
        for byte in data {
            result ^= UInt32(byte)
            for _ in 0 ..< 8 {
                result = (result >> 1) ^ ((result & 1) == 1 ? 0xedb88320 : 0)
            }
        }
        return ~result
    }
}

private extension Data {
    mutating func kyoAppend<T: FixedWidthInteger>(_ value: T) {
        var value = value.littleEndian
        Swift.withUnsafeBytes(of: &value) { self.append(contentsOf: $0) }
    }
}
