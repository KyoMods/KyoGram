import Foundation

public enum KyoPasscodeMigrationError: Error, Equatable {
    case invalidCredential
    case biometricMigrationUnavailable
    case destinationConflict
    case rollbackFailed
}

// Copies only the app's known passcode records; callers supply scoped Keychain operations.
public func kyoCopyPasscodeItems(
    readSource: (String) throws -> Data?,
    readDestination: (String) throws -> Data?,
    writeDestination: (String, Data) throws -> Void,
    deleteDestination: @escaping (String) throws -> Void
) throws -> (() -> Void) {
    let accounts = ["credential", "device", "attempts"]
    var source: [String: Data] = [:]
    var existing: [String: Data] = [:]
    for account in accounts {
        source[account] = try readSource(account)
        existing[account] = try readDestination(account)
    }
    if let credential = source["credential"] {
        guard let record = try JSONSerialization.jsonObject(with: credential) as? [String: Any],
              (record["version"] as? Int) == 1,
              let id = record["id"] as? String, !id.isEmpty else {
            throw KyoPasscodeMigrationError.invalidCredential
        }
        func isPresent(_ key: String) -> Bool {
            guard let value = record[key] else { return false }
            return !(value is NSNull)
        }
        let hasBiometricCleanup: Bool
        if let cleanup = record["biometricCleanup"], !(cleanup is NSNull) {
            if let entries = cleanup as? [Any] {
                hasBiometricCleanup = !entries.isEmpty
            } else {
                hasBiometricCleanup = true
            }
        } else {
            hasBiometricCleanup = false
        }
        if isPresent("biometricAccount") || isPresent("pendingBiometricAccount") || hasBiometricCleanup {
            throw KyoPasscodeMigrationError.biometricMigrationUnavailable
        }
    }
    for account in accounts {
        if let value = existing[account], value != source[account] {
            throw KyoPasscodeMigrationError.destinationConflict
        }
    }
    var created: [String] = []
    do {
        for account in accounts {
            if let value = source[account], existing[account] == nil {
                try writeDestination(account, value)
                created.append(account)
            }
        }
    } catch {
        var rollbackFailed = false
        for account in created.reversed() {
            do { try deleteDestination(account) } catch { rollbackFailed = true }
        }
        if rollbackFailed { throw KyoPasscodeMigrationError.rollbackFailed }
        throw error
    }
    return {
        for account in created.reversed() {
            do { try deleteDestination(account) }
            catch { NSLog("KyoGram passcode migration rollback failed: %@", String(describing: error)) }
        }
    }
}
