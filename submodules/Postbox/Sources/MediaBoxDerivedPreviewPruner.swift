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

final class MediaBoxPreviewPruneCancellation {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.cancelled
    }

    func cancel() {
        self.lock.lock()
        self.cancelled = true
        self.lock.unlock()
    }

    // Only the very short filesystem commit runs under this lock. Scanning stays cancellable.
    func commitIfActive(_ remove: () -> Bool) -> Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        guard !self.cancelled else { return false }
        return remove()
    }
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

    static func prune(basePath: String, categories: Set<MediaBoxDerivedPreviewCategory>, olderThan cutoff: Date, maxFiles: Int, cancellation: MediaBoxPreviewPruneCancellation, canRemove: (String, String) -> Bool, didRemove: (String) -> Void) -> Int {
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
            if cancellation.isCancelled || removed >= maxFiles || scanned >= 8_192 { break }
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
            if cancellation.commitIfActive({
                // Recheck identity after the in-use query; MediaBox writes on a serial queue,
                // but an extension can still replace the shared on-disk files.
                var latest = stat()
                var latestOriginal = stat()
                guard fstatat(cacheDescriptor, name, &latest, AT_SYMLINK_NOFOLLOW) == 0,
                      regularFile(latest), latest.st_dev == preview.st_dev, latest.st_ino == preview.st_ino,
                      latest.st_size == preview.st_size, modificationTime(latest) < minTimestamp,
                      fstatat(rootDescriptor, item.source, &latestOriginal, AT_SYMLINK_NOFOLLOW) == 0,
                      regularFile(latestOriginal), latestOriginal.st_dev == original.st_dev,
                      latestOriginal.st_ino == original.st_ino, latestOriginal.st_size == original.st_size else { return false }
                // unlinkat without AT_REMOVEDIR can only remove the known derived child, not its target.
                return unlinkat(cacheDescriptor, name, 0) == 0
            }) {
                removed += 1
                didRemove(name)
            }
        }
        return removed
    }
}
