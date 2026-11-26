import Foundation

public enum AstroKeychainAccess: Equatable {
    case available
    case missingEntitlement
    case identityMissing
    case failure(Int32)
}

public enum AstroStartupStorageError: Error, Equatable {
    case invalidIdentity
    case keychainIdentityMissing
    case privateKeychainMissingEntitlement
    case sharedStorageUnavailable
    case keychain(Int32)
}

public struct AstroStartupStorage {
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

    public static func resolve(
        applicationSupportURL: URL,
        sharedContainerURL: URL?,
        groupIdentifier: String,
        sharedKeychainAccessGroup: String?,
        keychainAccess: (String?, String?, Bool) -> AstroKeychainAccess,
        fileManager: FileManager = .default,
        makeScope: () -> String = { UUID().uuidString }
    ) throws -> AstroStartupStorage {
        let standaloneURL = applicationSupportURL.appendingPathComponent("AstroGramStandalone", isDirectory: true)
        let identityDirectoryURL = applicationSupportURL.appendingPathComponent("AstroGram", isDirectory: true)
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
            switch identity.mode {
            case .standalone:
                guard let scope = identity.scope else {
                    throw AstroStartupStorageError.invalidIdentity
                }
                switch keychainAccess(nil, scope, false) {
                case .available:
                    return AstroStartupStorage(baseURL: standaloneURL, mode: .standalone, privateKeychainScope: scope, standaloneNoticePending: !identity.noticeAcknowledged, usesPrivateKeychain: true, identityURL: storedIdentityURL)
                case .identityMissing:
                    throw AstroStartupStorageError.keychainIdentityMissing
                case .missingEntitlement:
                    throw AstroStartupStorageError.privateKeychainMissingEntitlement
                case let .failure(status):
                    throw AstroStartupStorageError.keychain(status)
                }
            case .shared:
                guard identity.groupIdentifier == groupIdentifier,
                      let sharedContainerURL,
                      identity.sharedContainerPath == sharedContainerURL.standardizedFileURL.path,
                      let sharedKeychainAccessGroup else {
                    throw AstroStartupStorageError.sharedStorageUnavailable
                }
                switch keychainAccess(sharedKeychainAccessGroup, nil, false) {
                case .available:
                    return AstroStartupStorage(baseURL: sharedContainerURL, mode: .shared, privateKeychainScope: nil, standaloneNoticePending: false, usesPrivateKeychain: false, identityURL: storedIdentityURL)
                case .identityMissing, .missingEntitlement:
                    throw AstroStartupStorageError.sharedStorageUnavailable
                case let .failure(status):
                    throw AstroStartupStorageError.keychain(status)
                }
            }
        }
        guard !fileManager.fileExists(atPath: databaseURL.path) else {
            throw AstroStartupStorageError.invalidIdentity
        }

        if let sharedContainerURL, let sharedKeychainAccessGroup {
            switch keychainAccess(sharedKeychainAccessGroup, nil, false) {
            case .available:
                let identity = Identity(scope: nil, noticeAcknowledged: true, mode: .shared, groupIdentifier: groupIdentifier, sharedContainerPath: sharedContainerURL.standardizedFileURL.path)
                try Self.writeIdentity(identity, to: identityURL, fileManager: fileManager)
                return AstroStartupStorage(baseURL: sharedContainerURL, mode: .shared, privateKeychainScope: nil, standaloneNoticePending: false, usesPrivateKeychain: false, identityURL: identityURL)
            case .missingEntitlement:
                break
            case .identityMissing:
                throw AstroStartupStorageError.invalidIdentity
            case let .failure(status):
                throw AstroStartupStorageError.keychain(status)
            }
        }

        switch keychainAccess(nil, nil, false) {
        case .available:
            break
        case .missingEntitlement:
            throw AstroStartupStorageError.privateKeychainMissingEntitlement
        case .identityMissing:
            throw AstroStartupStorageError.invalidIdentity
        case let .failure(status):
            throw AstroStartupStorageError.keychain(status)
        }

        let scope = makeScope()
        guard UUID(uuidString: scope) != nil else {
            throw AstroStartupStorageError.invalidIdentity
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
                throw AstroStartupStorageError.keychainIdentityMissing
            case .missingEntitlement:
                throw AstroStartupStorageError.privateKeychainMissingEntitlement
            case let .failure(status):
                throw AstroStartupStorageError.keychain(status)
            }
            guard case .available = keychainAccess(nil, scope, false) else {
                throw AstroStartupStorageError.keychainIdentityMissing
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

        return AstroStartupStorage(baseURL: standaloneURL, mode: .standalone, privateKeychainScope: scope, standaloneNoticePending: true, usesPrivateKeychain: true, identityURL: identityURL)
    }

    public func acknowledgeStandaloneNotice() throws {
        guard self.mode == .standalone, let identityURL = self.identityURL,
              let scope = self.privateKeychainScope else {
            return
        }
        let identity = Self.Identity(scope: scope, noticeAcknowledged: true, mode: .standalone, groupIdentifier: nil, sharedContainerPath: nil)
        try Self.writeIdentity(identity, to: identityURL, fileManager: .default)
    }

    private struct Identity: Codable {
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
            // ASTROGRAM: Existing identity markers predate shared-mode pinning and represent standalone storage.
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
                throw AstroStartupStorageError.invalidIdentity
            }
            let identity = try PropertyListDecoder().decode(Identity.self, from: Data(contentsOf: identityURL, options: .mappedIfSafe))
            guard identity.mode == .shared || identity.scope.flatMap(UUID.init(uuidString:)) != nil,
                  identity.mode != .shared || (identity.scope == nil && identity.groupIdentifier?.hasPrefix("group.") == true) else {
                throw AstroStartupStorageError.invalidIdentity
            }
            return identity
        } catch let error as AstroStartupStorageError {
            throw error
        } catch {
            throw AstroStartupStorageError.invalidIdentity
        }
    }
}
