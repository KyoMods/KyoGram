import Foundation

public enum KyoKeychainAccess: Equatable {
    case available
    case missingEntitlement
    case identityMissing
    case failure(Int32)
}

public enum KyoStartupStorageError: Error, Equatable {
    case invalidIdentity
    case keychainIdentityMissing
    case privateKeychainMissingEntitlement
    case sharedStorageUnavailable
    case keychain(Int32)
    case migrationUnavailable
}

public struct KyoStartupStorage {
    public enum Mode: Equatable, Codable {
        case shared
        case standalone
    }

    public let baseURL: URL
    public let mode: Mode
    public let privateKeychainScope: String?
    public let standaloneNoticePending: Bool
    public let usesPrivateKeychain: Bool

    private let identityURL: URL?

    private init(baseURL: URL, mode: Mode, privateKeychainScope: String?, standaloneNoticePending: Bool, usesPrivateKeychain: Bool, identityURL: URL?) {
        self.baseURL = baseURL
        self.mode = mode
        self.privateKeychainScope = privateKeychainScope
        self.standaloneNoticePending = standaloneNoticePending
        self.usesPrivateKeychain = usesPrivateKeychain
        self.identityURL = identityURL
    }

    public static func currentMode(applicationSupportURL: URL, fileManager: FileManager = .default) throws -> Mode? {
        let current = applicationSupportURL.appendingPathComponent("KyoGram/.storage-identity")
        let legacy = applicationSupportURL.appendingPathComponent("KyoGramStandalone/.storage-identity")
        if fileManager.fileExists(atPath: current.path) {
            return try Self.readIdentity(at: current, fileManager: fileManager).mode
        } else if fileManager.fileExists(atPath: legacy.path) {
            return try Self.readIdentity(at: legacy, fileManager: fileManager).mode
        }
        return nil
    }

    // Restores an already established mode; it never overwrites either database.
    public static func restoreMode(
        _ requested: Mode,
        applicationSupportURL: URL,
        sharedContainerURL: URL?,
        groupIdentifier: String,
        sharedKeychainAccessGroup: String?,
        keychainAccess: (String?, String?, Bool) -> KyoKeychainAccess,
        fileManager: FileManager = .default
    ) throws {
        let identityDirectory = applicationSupportURL.appendingPathComponent("KyoGram", isDirectory: true)
        let identityURL = identityDirectory.appendingPathComponent(".storage-identity")
        let legacyURL = applicationSupportURL.appendingPathComponent("KyoGramStandalone/.storage-identity")
        let currentURL = fileManager.fileExists(atPath: identityURL.path) ? identityURL : legacyURL
        let current = try Self.readIdentity(at: currentURL, fileManager: fileManager)
        guard current.mode != requested else { return }
        let requestedName = requested == .standalone ? "standalone" : "shared"
        let targetURL = identityDirectory.appendingPathComponent(".storage-identity.\(requestedName)")
        let target = try Self.readIdentity(at: targetURL, fileManager: fileManager)
        guard target.mode == requested else { throw KyoStartupStorageError.invalidIdentity }
        switch requested {
        case .standalone:
            guard let scope = target.scope, UUID(uuidString: scope) != nil,
                  fileManager.fileExists(atPath: applicationSupportURL.appendingPathComponent("KyoGramStandalone/telegram-data").path),
                  case .available = keychainAccess(nil, scope, false) else {
                throw KyoStartupStorageError.migrationUnavailable
            }
        case .shared:
            guard let sharedContainerURL, let sharedKeychainAccessGroup,
                  target.groupIdentifier == groupIdentifier,
                  target.sharedContainerPath.map(Self.normalizedSharedContainerPath) == Self.normalizedSharedContainerPath(sharedContainerURL),
                  fileManager.fileExists(atPath: sharedContainerURL.appendingPathComponent("telegram-data").path),
                  case .available = keychainAccess(sharedKeychainAccessGroup, target.scope, false) else {
                throw KyoStartupStorageError.sharedStorageUnavailable
            }
        }
        let currentName = current.mode == .standalone ? "standalone" : "shared"
        let backupURL = identityDirectory.appendingPathComponent(".storage-identity.\(currentName)")
        if fileManager.fileExists(atPath: backupURL.path) {
            guard try Self.readIdentity(at: backupURL, fileManager: fileManager) == current else {
                throw KyoStartupStorageError.migrationUnavailable
            }
        } else {
            try Self.writeIdentity(current, to: backupURL, fileManager: fileManager)
        }
        try Self.writeIdentity(target, to: identityURL, fileManager: fileManager)
    }

    // The caller must invoke this before opening any account database.
    public static func migrateStandaloneToShared(
        applicationSupportURL: URL,
        sharedContainerURL: URL,
        groupIdentifier: String,
        sharedKeychainAccessGroup: String,
        keychainAccess: (String?, String?, Bool) -> KyoKeychainAccess,
        migrateKeychain: (String, String, String) throws -> (() -> Void),
        fileManager: FileManager = .default
    ) throws {
        let standaloneURL = applicationSupportURL.appendingPathComponent("KyoGramStandalone", isDirectory: true)
        let identityDirectory = applicationSupportURL.appendingPathComponent("KyoGram", isDirectory: true)
        let identityURL = identityDirectory.appendingPathComponent(".storage-identity")
        let legacyURL = standaloneURL.appendingPathComponent(".storage-identity")
        let currentURL = fileManager.fileExists(atPath: identityURL.path) ? identityURL : legacyURL
        let identity = try Self.readIdentity(at: currentURL, fileManager: fileManager)
        guard identity.mode == .standalone, let scope = identity.scope, UUID(uuidString: scope) != nil else {
            throw KyoStartupStorageError.migrationUnavailable
        }
        guard case .available = keychainAccess(nil, scope, false),
              case .available = keychainAccess(sharedKeychainAccessGroup, nil, false) else {
            throw KyoStartupStorageError.migrationUnavailable
        }
        guard !fileManager.fileExists(atPath: sharedContainerURL.path) else {
            throw KyoStorageCopyError.destinationExists
        }
        let stage = sharedContainerURL.deletingLastPathComponent().appendingPathComponent(".kyogram-migration-\(UUID().uuidString)", isDirectory: true)
        var committed = false
        var movedToShared = false
        var rollbackKeychain: (() -> Void)?
        defer {
            if !committed {
                rollbackKeychain?()
                if movedToShared {
                    try? fileManager.removeItem(at: sharedContainerURL)
                }
            }
            try? fileManager.removeItem(at: stage)
        }
        try kyoCopyStorage(source: standaloneURL, destination: stage, fileManager: fileManager)
        // The legacy marker contains the standalone Keychain namespace, not shared data.
        let copiedLegacyIdentity = stage.appendingPathComponent(".storage-identity")
        if fileManager.fileExists(atPath: copiedLegacyIdentity.path) {
            try fileManager.removeItem(at: copiedLegacyIdentity)
        }
        let sharedIdentityScope = UUID().uuidString
        rollbackKeychain = try migrateKeychain(scope, sharedKeychainAccessGroup, sharedIdentityScope)
        #if os(iOS)
        try fileManager.createDirectory(at: identityDirectory, withIntermediateDirectories: true, attributes: [
            .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
        ])
        #else
        try fileManager.createDirectory(at: identityDirectory, withIntermediateDirectories: true)
        #endif
        var backupValues = URLResourceValues()
        backupValues.isExcludedFromBackup = true
        var excludedIdentityDirectory = identityDirectory
        try? excludedIdentityDirectory.setResourceValues(backupValues)
        let backupURL = identityDirectory.appendingPathComponent(".storage-identity.standalone")
        let original = try Data(contentsOf: currentURL)
        if fileManager.fileExists(atPath: backupURL.path) {
            guard try Self.readIdentity(at: backupURL, fileManager: fileManager) == identity else { throw KyoStartupStorageError.migrationUnavailable }
        } else {
            #if os(iOS)
            try original.write(to: backupURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try original.write(to: backupURL, options: .atomic)
            #endif
        }
        try fileManager.moveItem(at: stage, to: sharedContainerURL)
        movedToShared = true
        let sharedIdentity = Identity(scope: sharedIdentityScope, noticeAcknowledged: true, mode: .shared, groupIdentifier: groupIdentifier, sharedContainerPath: Self.normalizedSharedContainerPath(sharedContainerURL))
        try Self.writeIdentity(sharedIdentity, to: identityURL, fileManager: fileManager)
        committed = true
    }

    public static func resolve(
        applicationSupportURL: URL,
        sharedContainerURL: URL?,
        groupIdentifier: String,
        sharedKeychainAccessGroup: String?,
        keychainAccess: (String?, String?, Bool) -> KyoKeychainAccess,
        requiredExistingMode: Mode? = nil,
        fileManager: FileManager = .default,
        makeScope: () -> String = { UUID().uuidString }
    ) throws -> KyoStartupStorage {
        let standaloneURL = applicationSupportURL.appendingPathComponent("KyoGramStandalone", isDirectory: true)
        let identityDirectoryURL = applicationSupportURL.appendingPathComponent("KyoGram", isDirectory: true)
        let identityURL = identityDirectoryURL.appendingPathComponent(".storage-identity")
        let legacyIdentityURL = standaloneURL.appendingPathComponent(".storage-identity")
        let databaseURL = standaloneURL.appendingPathComponent("telegram-data", isDirectory: true)

        let storedIdentityURL: URL?
        if fileManager.fileExists(atPath: identityURL.path) {
            storedIdentityURL = identityURL
        } else if fileManager.fileExists(atPath: legacyIdentityURL.path) {
            storedIdentityURL = legacyIdentityURL
        } else {
            storedIdentityURL = nil
        }

        if let storedIdentityURL {
            let identity = try Self.readIdentity(at: storedIdentityURL, fileManager: fileManager)
            // A retry or locked background launch may only reopen its established mode.
            // In particular, do not enter first-install setup if it is no longer visible.
            if let requiredExistingMode, identity.mode != requiredExistingMode {
                throw requiredExistingMode == .shared ? KyoStartupStorageError.sharedStorageUnavailable : .invalidIdentity
            }
            switch identity.mode {
            case .standalone:
                guard let scope = identity.scope else {
                    throw KyoStartupStorageError.invalidIdentity
                }
                switch keychainAccess(nil, scope, false) {
                case .available:
                    return KyoStartupStorage(baseURL: standaloneURL, mode: .standalone, privateKeychainScope: scope, standaloneNoticePending: !identity.noticeAcknowledged, usesPrivateKeychain: true, identityURL: storedIdentityURL)
                case .identityMissing:
                    throw KyoStartupStorageError.keychainIdentityMissing
                case .missingEntitlement:
                    throw KyoStartupStorageError.privateKeychainMissingEntitlement
                case let .failure(status):
                    throw KyoStartupStorageError.keychain(status)
                }
            case .shared:
                guard identity.groupIdentifier == groupIdentifier,
                      let sharedContainerURL,
                      identity.sharedContainerPath.map(Self.normalizedSharedContainerPath) == Self.normalizedSharedContainerPath(sharedContainerURL),
                      let sharedKeychainAccessGroup else {
                    throw KyoStartupStorageError.sharedStorageUnavailable
                }
                switch keychainAccess(sharedKeychainAccessGroup, identity.scope, false) {
                case .available:
                    return KyoStartupStorage(baseURL: sharedContainerURL, mode: .shared, privateKeychainScope: nil, standaloneNoticePending: false, usesPrivateKeychain: false, identityURL: storedIdentityURL)
                case .identityMissing, .missingEntitlement:
                    throw KyoStartupStorageError.sharedStorageUnavailable
                case let .failure(status):
                    throw KyoStartupStorageError.keychain(status)
                }
            }
        }
        if let requiredExistingMode {
            throw requiredExistingMode == .shared ? KyoStartupStorageError.sharedStorageUnavailable : .invalidIdentity
        }
        guard !fileManager.fileExists(atPath: databaseURL.path) else {
            throw KyoStartupStorageError.invalidIdentity
        }

        if let sharedContainerURL, let sharedKeychainAccessGroup {
            switch keychainAccess(sharedKeychainAccessGroup, nil, false) {
            case .available:
                let identity = Identity(scope: nil, noticeAcknowledged: true, mode: .shared, groupIdentifier: groupIdentifier, sharedContainerPath: Self.normalizedSharedContainerPath(sharedContainerURL))
                try Self.writeIdentity(identity, to: identityURL, fileManager: fileManager)
                return KyoStartupStorage(baseURL: sharedContainerURL, mode: .shared, privateKeychainScope: nil, standaloneNoticePending: false, usesPrivateKeychain: false, identityURL: identityURL)
            case .missingEntitlement:
                break
            case .identityMissing:
                throw KyoStartupStorageError.invalidIdentity
            case let .failure(status):
                throw KyoStartupStorageError.keychain(status)
            }
        }

        switch keychainAccess(nil, nil, false) {
        case .available:
            break
        case .missingEntitlement:
            throw KyoStartupStorageError.privateKeychainMissingEntitlement
        case .identityMissing:
            throw KyoStartupStorageError.invalidIdentity
        case let .failure(status):
            throw KyoStartupStorageError.keychain(status)
        }

        let scope = makeScope()
        guard UUID(uuidString: scope) != nil else {
            throw KyoStartupStorageError.invalidIdentity
        }
        do {
            #if os(iOS)
            let directoryAttributes: [FileAttributeKey: Any] = [
                .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
            ]
            #else
            let directoryAttributes: [FileAttributeKey: Any] = [:]
            #endif
            try fileManager.createDirectory(
                at: standaloneURL,
                withIntermediateDirectories: true,
                attributes: directoryAttributes
            )
            switch keychainAccess(nil, scope, true) {
            case .available:
                break
            case .identityMissing:
                throw KyoStartupStorageError.keychainIdentityMissing
            case .missingEntitlement:
                throw KyoStartupStorageError.privateKeychainMissingEntitlement
            case let .failure(status):
                throw KyoStartupStorageError.keychain(status)
            }
            guard case .available = keychainAccess(nil, scope, false) else {
                throw KyoStartupStorageError.keychainIdentityMissing
            }
            let identity = Identity(scope: scope, noticeAcknowledged: false, mode: .standalone, groupIdentifier: nil, sharedContainerPath: nil)
            try Self.writeIdentity(identity, to: identityURL, fileManager: fileManager)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var backupURL = standaloneURL
            try? backupURL.setResourceValues(values)
        } catch {
            try? fileManager.removeItem(at: identityURL)
            throw error
        }

        return KyoStartupStorage(baseURL: standaloneURL, mode: .standalone, privateKeychainScope: scope, standaloneNoticePending: true, usesPrivateKeychain: true, identityURL: identityURL)
    }

    public func acknowledgeStandaloneNotice() throws {
        guard self.mode == .standalone, let identityURL = self.identityURL,
              let scope = self.privateKeychainScope else {
            return
        }
        let identity = Self.Identity(scope: scope, noticeAcknowledged: true, mode: .standalone, groupIdentifier: nil, sharedContainerPath: nil)
        try Self.writeIdentity(identity, to: identityURL, fileManager: .default)
    }

    // Read-only diagnostics for the startup recovery screen; never mutates storage or Keychain.
    public static func sharedStorageDiagnosticSummary(
        applicationSupportURL: URL,
        sharedContainerURL: URL?,
        groupIdentifier: String,
        sharedKeychainAccessGroup: String?,
        keychainAccess: (String?, String?, Bool) -> KyoKeychainAccess,
        requiredExistingMode: Mode? = nil,
        fileManager: FileManager = .default
    ) -> String {
        let standaloneURL = applicationSupportURL.appendingPathComponent("KyoGramStandalone", isDirectory: true)
        let identityURL = applicationSupportURL.appendingPathComponent("KyoGram/.storage-identity")
        let legacyIdentityURL = standaloneURL.appendingPathComponent(".storage-identity")
        let storedIdentityURL: URL?
        if fileManager.fileExists(atPath: identityURL.path) {
            storedIdentityURL = identityURL
        } else if fileManager.fileExists(atPath: legacyIdentityURL.path) {
            storedIdentityURL = legacyIdentityURL
        } else {
            storedIdentityURL = nil
        }

        guard let storedIdentityURL else {
            let required = requiredExistingMode.map { String(describing: $0) } ?? "nil"
            return "reason=identityMissing requiredMode=\(required) group=\(groupIdentifier) container=\(sharedContainerURL == nil ? "nil" : "present") keychainGroup=\(sharedKeychainAccessGroup ?? "nil")"
        }
        let identity: Identity
        do {
            identity = try Self.readIdentity(at: storedIdentityURL, fileManager: fileManager)
        } catch {
            return "reason=invalidIdentity group=\(groupIdentifier) container=\(sharedContainerURL == nil ? "nil" : "present") keychainGroup=\(sharedKeychainAccessGroup ?? "nil")"
        }
        if let requiredExistingMode, identity.mode != requiredExistingMode {
            return "reason=modeMismatch stored=\(identity.mode) required=\(requiredExistingMode) group=\(groupIdentifier)"
        }
        guard identity.mode == .shared else {
            return "reason=standaloneMode group=\(groupIdentifier)"
        }
        if identity.groupIdentifier != groupIdentifier {
            return "reason=groupMismatch stored=\(identity.groupIdentifier ?? "nil") current=\(groupIdentifier)"
        }
        guard let sharedContainerURL else {
            return "reason=containerUnavailable group=\(groupIdentifier)"
        }
        let storedPath = identity.sharedContainerPath.map(Self.normalizedSharedContainerPath) ?? "nil"
        let currentPath = Self.normalizedSharedContainerPath(sharedContainerURL)
        if storedPath != currentPath {
            return "reason=containerPathMismatch group=\(groupIdentifier) stored=\(storedPath) current=\(currentPath)"
        }
        guard let sharedKeychainAccessGroup else {
            return "reason=keychainAccessGroupUnavailable group=\(groupIdentifier)"
        }
        switch keychainAccess(sharedKeychainAccessGroup, identity.scope, false) {
        case .available:
            return "reason=available group=\(groupIdentifier) keychainGroup=\(sharedKeychainAccessGroup)"
        case .identityMissing:
            return "reason=keychainIdentityMissing group=\(groupIdentifier) keychainGroup=\(sharedKeychainAccessGroup) hasScope=\(identity.scope != nil)"
        case .missingEntitlement:
            return "reason=keychainMissingEntitlement group=\(groupIdentifier) keychainGroup=\(sharedKeychainAccessGroup)"
        case let .failure(status):
            return "reason=keychainFailure group=\(groupIdentifier) keychainGroup=\(sharedKeychainAccessGroup) status=\(status)"
        }
    }

    // Purely lexical standardization avoids Foundation's `standardizedFileURL`
    // behavior on Darwin, which strips `/private` only after the path exists on disk.
    private static func normalizedSharedContainerPath(_ url: URL) -> String {
        return Self.normalizedSharedContainerPath(url.standardized.path)
    }

    private static func normalizedSharedContainerPath(_ rawPath: String) -> String {
        var standardized = URL(fileURLWithPath: rawPath).standardized.path
        while standardized.count > 1 && standardized.hasSuffix("/") {
            standardized.removeLast()
        }
        for root in ["/var", "/tmp", "/etc"] {
            let privateRoot = "/private" + root
            if standardized == privateRoot {
                return root
            }
            if standardized.hasPrefix(privateRoot + "/") {
                return String(standardized.dropFirst("/private".count))
            }
        }
        return standardized
    }

    private struct Identity: Codable, Equatable {
        let scope: String?
        let noticeAcknowledged: Bool
        let mode: Mode
        let groupIdentifier: String?
        let sharedContainerPath: String?

        init(scope: String?, noticeAcknowledged: Bool, mode: Mode, groupIdentifier: String?, sharedContainerPath: String?) {
            self.scope = scope
            self.noticeAcknowledged = noticeAcknowledged
            self.mode = mode
            self.groupIdentifier = groupIdentifier
            self.sharedContainerPath = sharedContainerPath
        }

        private enum CodingKeys: String, CodingKey {
            case scope
            case noticeAcknowledged
            case mode
            case groupIdentifier
            case sharedContainerPath
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.scope = try container.decodeIfPresent(String.self, forKey: .scope)
            self.noticeAcknowledged = try container.decode(Bool.self, forKey: .noticeAcknowledged)
            // KYOGRAM: Existing identity markers predate shared-mode pinning and represent standalone storage.
            self.mode = try container.decodeIfPresent(Mode.self, forKey: .mode) ?? .standalone
            self.groupIdentifier = try container.decodeIfPresent(String.self, forKey: .groupIdentifier)
            self.sharedContainerPath = try container.decodeIfPresent(String.self, forKey: .sharedContainerPath)
        }
    }

    private static func writeIdentity(_ identity: Identity, to identityURL: URL, fileManager: FileManager) throws {
        let data = try PropertyListEncoder().encode(identity)
        #if os(iOS)
        try fileManager.createDirectory(at: identityURL.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [
            .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
        ])
        try data.write(to: identityURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try fileManager.createDirectory(at: identityURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: identityURL, options: .atomic)
        #endif
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var markerDirectoryURL = identityURL.deletingLastPathComponent()
        try? markerDirectoryURL.setResourceValues(values)
    }

    private static func readIdentity(at identityURL: URL, fileManager: FileManager) throws -> Identity {
        do {
            let attributes = try fileManager.attributesOfItem(atPath: identityURL.path)
            guard let size = attributes[.size] as? NSNumber, size.intValue <= 1024 else {
                throw KyoStartupStorageError.invalidIdentity
            }
            let identity = try PropertyListDecoder().decode(Identity.self, from: Data(contentsOf: identityURL, options: .mappedIfSafe))
            guard identity.mode == .shared || identity.scope.flatMap(UUID.init(uuidString:)) != nil,
                  identity.mode != .shared || ((identity.scope == nil || identity.scope.flatMap(UUID.init(uuidString:)) != nil) && identity.groupIdentifier?.hasPrefix("group.") == true && identity.sharedContainerPath?.isEmpty == false) else {
                throw KyoStartupStorageError.invalidIdentity
            }
            return identity
        } catch let error as KyoStartupStorageError {
            throw error
        } catch {
            throw KyoStartupStorageError.invalidIdentity
        }
    }
}
