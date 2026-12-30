import Foundation
import CryptoKit
import Darwin

public enum KyoStorageCopyError: Error, Equatable {
    case sourceUnavailable
    case destinationExists
    case unsupportedItem
    case sourceChanged
    case verificationFailed
}

private func kyoIsBroadcastPipe(_ item: URL, source: URL) -> Bool {
    let prefix = source.path + "/telegram-data/"
    guard item.path.hasPrefix(prefix) else { return false }
    let relative = String(item.path.dropFirst(prefix.count))
    guard relative.hasPrefix("broadcast-coordination/") || relative.hasPrefix("embedded-broadcast-coordination/") else { return false }
    var info = stat()
    guard lstat(item.path, &info) == 0 else { return false }
    return (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFIFO)
}

private final class KyoStorageCopyDelegate: NSObject, FileManagerDelegate {
    let source: URL
    init(source: URL) { self.source = source }
    func fileManager(_ fileManager: FileManager, shouldCopyItemAt srcURL: URL, to dstURL: URL) -> Bool {
        // Telegram recreates these named pipes when a broadcast starts.
        return !kyoIsBroadcastPipe(srcURL, source: self.source)
    }
}

// The caller must ensure the source is closed and no process can mutate it.
public func kyoCopyStorage(source: URL, destination: URL, fileManager: FileManager = .default) throws {
    guard let resolved = realpath(source.path, nil) else { throw KyoStorageCopyError.sourceUnavailable }
    defer { free(resolved) }
    let source = URL(fileURLWithFileSystemRepresentation: resolved, isDirectory: true, relativeTo: nil)
    var isDirectory: ObjCBool = false
    guard fileManager.fileExists(atPath: source.path, isDirectory: &isDirectory), isDirectory.boolValue else {
        throw KyoStorageCopyError.sourceUnavailable
    }
    guard !fileManager.fileExists(atPath: destination.path) else {
        throw KyoStorageCopyError.destinationExists
    }
    let parent = destination.deletingLastPathComponent()
    #if os(iOS)
    try fileManager.createDirectory(at: parent, withIntermediateDirectories: true, attributes: [
        .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
    ])
    #else
    try fileManager.createDirectory(at: parent, withIntermediateDirectories: true)
    #endif
    let staging = parent.appendingPathComponent(".kyogram-copy-\(UUID().uuidString)", isDirectory: true)
    defer { try? fileManager.removeItem(at: staging) }
    let copyingManager = FileManager()
    let copyDelegate = KyoStorageCopyDelegate(source: source)
    copyingManager.delegate = copyDelegate
    try withExtendedLifetime(copyDelegate) {
        try copyingManager.copyItem(at: source, to: staging)
    }

    let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
    var enumerationError: Error?
    guard let enumerator = fileManager.enumerator(at: source, includingPropertiesForKeys: Array(keys), options: [], errorHandler: { _, error in
        enumerationError = error
        return false
    }) else {
        throw KyoStorageCopyError.sourceUnavailable
    }
    var sourceCount = 0
    for case let item as URL in enumerator {
        if kyoIsBroadcastPipe(item, source: source) { continue }
        sourceCount += 1
        let prefix = source.path + "/"
        guard item.path.hasPrefix(prefix) else { throw KyoStorageCopyError.verificationFailed }
        let relative = String(item.path.dropFirst(prefix.count))
        let copied = staging.appendingPathComponent(relative)
        let before = try item.resourceValues(forKeys: keys)
        let actual = try copied.resourceValues(forKeys: keys)
        guard before.isSymbolicLink != true, actual.isSymbolicLink != true else {
            throw KyoStorageCopyError.unsupportedItem
        }
        if before.isDirectory == true {
            guard actual.isDirectory == true else { throw KyoStorageCopyError.verificationFailed }
        } else if before.isRegularFile == true {
            guard actual.isRegularFile == true, before.fileSize == actual.fileSize else {
                throw KyoStorageCopyError.verificationFailed
            }
            guard try kyoFileDigest(item) == kyoFileDigest(copied) else {
                throw KyoStorageCopyError.verificationFailed
            }
            let after = try URL(fileURLWithPath: item.path).resourceValues(forKeys: keys)
            guard before.fileSize == after.fileSize, before.contentModificationDate == after.contentModificationDate else {
                throw KyoStorageCopyError.sourceChanged
            }
        } else {
            throw KyoStorageCopyError.unsupportedItem
        }
    }
    if let enumerationError { throw enumerationError }
    guard let copiedEnumerator = fileManager.enumerator(at: staging, includingPropertiesForKeys: nil) else {
        throw KyoStorageCopyError.verificationFailed
    }
    var copiedCount = 0
    for case _ as URL in copiedEnumerator { copiedCount += 1 }
    guard sourceCount == copiedCount else { throw KyoStorageCopyError.sourceChanged }
    guard !fileManager.fileExists(atPath: destination.path) else {
        throw KyoStorageCopyError.destinationExists
    }
    try fileManager.moveItem(at: staging, to: destination)
}

private func kyoFileDigest(_ url: URL) throws -> SHA256.Digest {
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    var hash = SHA256()
    while true {
        let hasData = try autoreleasepool { () throws -> Bool in
            guard let data = try handle.read(upToCount: 1024 * 1024), !data.isEmpty else { return false }
            hash.update(data: data)
            return true
        }
        if !hasData { break }
    }
    return hash.finalize()
}
