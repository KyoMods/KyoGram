import Foundation
#if os(Linux)
import Glibc
#else
import Darwin
#endif

public enum MediaBoxDerivedPreviewCategory: Hashable {
    case videoFirstFrames
    case stickerFirstFrames
}

enum MediaBoxDerivedPreviewPruner {
    static func parse(_ name: String) -> (source: String, representation: String, category: MediaBoxDerivedPreviewCategory)? {
        let parts = name.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0].range(of: #"^telegram-cloud-document-[0-9]+--?[0-9]+$"#, options: .regularExpression) != nil else { return nil }
        let source = String(parts[0])
        let representation = String(parts[1])
        if representation == "first-frame" || representation == "prefix-first-frame"
            || representation.range(of: #"^scaled-frame-[0-9]+x[0-9]+$"#, options: .regularExpression) != nil {
            return (source, representation, .videoFirstFrames)
        }
        if representation.range(of: #"^animated-sticker-first-frame-[0-9]+x[0-9]+(-fitz[0-9]+)?-v[0-9]+$"#, options: .regularExpression) != nil {
            return (source, representation, .stickerFirstFrames)
        }
        return nil
    }

    private static func regularFile(_ stat: stat) -> Bool {
        return (stat.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG)
    }

    private static func modificationTime(_ value: stat) -> TimeInterval {
        #if os(Linux)
        return TimeInterval(value.st_mtim.tv_sec)
        #else
        return TimeInterval(value.st_mtimespec.tv_sec)
        #endif
    }

    static func prune(basePath: String, categories: Set<MediaBoxDerivedPreviewCategory>, olderThan cutoff: Date, maxFiles: Int, shouldStop: () -> Bool, canRemove: (String, String) -> Bool) -> Int {
        guard !categories.isEmpty, maxFiles > 0 else { return 0 }
        let rootDescriptor = open(basePath, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        guard rootDescriptor >= 0 else { return 0 }
        defer { close(rootDescriptor) }
        let cacheDescriptor = openat(rootDescriptor, "cache", O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        guard cacheDescriptor >= 0 else { return 0 }
        defer { close(cacheDescriptor) }

        let cacheURL = URL(fileURLWithPath: basePath, isDirectory: true).appendingPathComponent("cache", isDirectory: true)
        guard let enumerator = FileManager.default.enumerator(at: cacheURL, includingPropertiesForKeys: [], options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants]) else { return 0 }
        var removed = 0
        var scanned = 0
        let minTimestamp = cutoff.timeIntervalSince1970
        for case let url as URL in enumerator {
            if shouldStop() || removed >= maxFiles || scanned >= 8_192 { break }
            scanned += 1
            let name = url.lastPathComponent
            guard let item = parse(name), categories.contains(item.category) else { continue }
            var preview = stat()
            guard fstatat(cacheDescriptor, name, &preview, AT_SYMLINK_NOFOLLOW) == 0,
                  regularFile(preview), preview.st_size > 0, modificationTime(preview) < minTimestamp else { continue }
            var original = stat()
            guard fstatat(rootDescriptor, item.source, &original, AT_SYMLINK_NOFOLLOW) == 0,
                  regularFile(original), original.st_size > 0,
                  canRemove(item.source, item.representation) else { continue }
            if shouldStop() { break }
            // unlinkat cannot remove a directory. Only the derived child can be unlinked;
            // it cannot target the original, a symlink target, chat data or user exports.
            if unlinkat(cacheDescriptor, name, 0) == 0 { removed += 1 }
        }
        return removed
    }
}
