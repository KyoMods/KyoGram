import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Retains our protected local copy until the system picker completes.
public final class KyoExportTemporaryFile {
    private static let storeLock = NSLock()
    private static var store: KyoArchiveTemporaryStore?

    private static func currentStore() throws -> KyoArchiveTemporaryStore {
        self.storeLock.lock()
        defer { self.storeLock.unlock() }
        if let store = self.store {
            return store
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("KyoGram-MessageExports-v1", isDirectory: true)
        let store = try KyoArchiveTemporaryStore(root: root)
        self.store = store
        return store
    }

    private let store: KyoArchiveTemporaryStore
    public let url: URL

    public convenience init(data: Data) throws {
        try self.init(data: data, store: Self.currentStore())
    }

    init(data: Data, store: KyoArchiveTemporaryStore) throws {
        self.url = try store.makeArchive(data: data)
        self.store = store
    }

    deinit {
        self.store.removeOwnedArchive(self.url.deletingLastPathComponent().lastPathComponent)
    }
}

/// A private, versioned subtree with a process-lifetime advisory lease. A new
/// store only reclaims positively marked archives left by a previous owner.
final class KyoArchiveTemporaryStore {
    private let root: URL
    private let rootDescriptor: Int32
    private let leaseDescriptor: Int32
    private static let leaseName = ".lease"
    static let markerName = ".kyogram-local-export"
    private static let itemPrefix = "export-"

    init(root: URL) throws {
        self.root = root
        #if os(iOS)
        let attributes: [FileAttributeKey: Any] = [.posixPermissions: 0o700, .protectionKey: FileProtectionType.complete]
        #else
        let attributes: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        #endif
        if !FileManager.default.fileExists(atPath: root.path) {
            do {
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false, attributes: attributes)
            } catch {
                // A concurrent process may have just created it. The descriptor
                // and lease below must still pass their checks.
                guard FileManager.default.fileExists(atPath: root.path) else { throw error }
            }
        }
        let rootDescriptor = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard rootDescriptor >= 0 else { throw CocoaError(.fileWriteUnknown) }
        guard fchmod(rootDescriptor, 0o700) == 0 else {
            close(rootDescriptor)
            throw CocoaError(.fileWriteUnknown)
        }
        #if os(iOS)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: root.path)
        #endif
        let lease = openat(rootDescriptor, Self.leaseName, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK, 0o600)
        guard lease >= 0 else {
            close(rootDescriptor)
            throw CocoaError(.fileWriteUnknown)
        }
        var state = stat()
        guard fstat(lease, &state) == 0, (state.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG),
              flock(lease, LOCK_EX | LOCK_NB) == 0 else {
            close(lease)
            close(rootDescriptor)
            throw CocoaError(.fileWriteUnknown)
        }
        self.rootDescriptor = rootDescriptor
        self.leaseDescriptor = lease
        for item in (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? [] {
            self.removeOwnedArchive(item)
        }
    }

    deinit {
        close(self.leaseDescriptor)
        close(self.rootDescriptor)
    }

    static func markerContents(_ directory: String) -> Data {
        return Data("KyoGram local message export v1\n\(directory)\n".utf8)
    }

    func makeArchive(data: Data) throws -> URL {
        let item = Self.itemPrefix + UUID().uuidString
        guard mkdirat(self.rootDescriptor, item, 0o700) == 0 else {
            throw CocoaError(.fileWriteUnknown)
        }
        let directory = self.root.appendingPathComponent(item, isDirectory: true)
        let url = directory.appendingPathComponent(KyoChatArchive.zipFilename, isDirectory: false)
        do {
            // Write the ownership marker before any message content. It is
            // only metadata and stays outside the ZIP shared with Files.
            try Self.markerContents(item).write(to: directory.appendingPathComponent(Self.markerName), options: .withoutOverwriting)
            #if os(iOS)
            try data.write(to: url, options: [.withoutOverwriting, .completeFileProtection])
            #else
            try data.write(to: url, options: .withoutOverwriting)
            #endif
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            self.removeOwnedArchive(item)
            // Covers an empty directory if creating the marker failed.
            _ = unlinkat(self.rootDescriptor, item, AT_REMOVEDIR)
            throw error
        }
        return url
    }

    func removeOwnedArchive(_ item: String) {
        guard item.hasPrefix(Self.itemPrefix),
              let uuid = UUID(uuidString: String(item.dropFirst(Self.itemPrefix.count))),
              item == Self.itemPrefix + uuid.uuidString else { return }
        let child = openat(self.rootDescriptor, item, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard child >= 0 else { return }
        defer { close(child) }
        let zipName = KyoChatArchive.zipFilename
        let listDescriptor = dup(child)
        guard listDescriptor >= 0 else { return }
        guard let dir = fdopendir(listDescriptor) else {
            close(listDescriptor)
            return
        }
        defer { closedir(dir) }
        var contents: [String] = []
        while let entry = readdir(dir) {
            let name = withUnsafePointer(to: entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(NAME_MAX) + 1) { String(cString: $0) }
            }
            if name == "." || name == ".." { continue }
            contents.append(name)
        }
        guard contents.contains(Self.markerName),
              contents.allSatisfy({ $0 == Self.markerName || $0 == zipName }) else { return }

        let marker = openat(child, Self.markerName, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
        guard marker >= 0 else { return }
        defer { close(marker) }
        let expected = Self.markerContents(item)
        var markerState = stat()
        guard fstat(marker, &markerState) == 0, (markerState.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG),
              markerState.st_size == expected.count,
              let data = try? FileHandle(fileDescriptor: marker, closeOnDealloc: false).read(upToCount: expected.count + 1),
              data == expected else { return }

        if contents.contains(zipName) {
            var archiveState = stat()
            guard fstatat(child, zipName, &archiveState, AT_SYMLINK_NOFOLLOW) == 0,
                  (archiveState.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG),
                  unlinkat(child, zipName, 0) == 0 else { return }
        }
        // Never remove recursively: an unrelated file introduced later remains
        // untouched and prevents empty-directory removal.
        guard unlinkat(child, Self.markerName, 0) == 0 else { return }
        _ = unlinkat(self.rootDescriptor, item, AT_REMOVEDIR)
    }
}
