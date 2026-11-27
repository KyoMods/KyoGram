import Foundation

public enum AstroPasscodeMigrationError: Error, Equatable {
    case invalidCredential
    case biometricMigrationUnavailable
    case destinationConflict
    case rollbackFailed
}

// Copies only the app's known passcode records; callers supply scoped Keychain operations.
public func astroCopyPasscodeItems(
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
            throw AstroPasscodeMigrationError.invalidCredential
        }
        if record["biometricAccount"] is String || record["pendingBiometricAccount"] is String || !(record["biometricCleanup"] as? [String] ?? []).isEmpty {
            throw AstroPasscodeMigrationError.biometricMigrationUnavailable
        }
    }
    for account in accounts {
        if let value = existing[account], value != source[account] {
            throw AstroPasscodeMigrationError.destinationConflict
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
        if rollbackFailed { throw AstroPasscodeMigrationError.rollbackFailed }
        throw error
    }
    return {
        for account in created.reversed() {
            do { try deleteDestination(account) }
            catch { NSLog("AstroGram passcode migration rollback failed: %@", String(describing: error)) }
        }
    }
}
