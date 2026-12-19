import Foundation

public enum AstroProfileOption: String, CaseIterable {
    case identifiers, creationDate, registrationDate, mutualContact
}

public struct AstroProfilePreferences {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public subscript(option: AstroProfileOption) -> Bool {
        get { return self.defaults.bool(forKey: "AstroGram.profile.\(option.rawValue)") }
        nonmutating set { self.defaults.set(newValue, forKey: "AstroGram.profile.\(option.rawValue)") }
    }

    public func alias(accountId: Int64) -> String? {
        return self.defaults.string(forKey: "AstroGram.profile.localAlias.\(accountId)")
    }

    public func setAlias(_ raw: String, accountId: Int64) {
        let oneLine = raw.components(separatedBy: .newlines).joined(separator: " ")
        let value = String(oneLine.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48))
        let key = "AstroGram.profile.localAlias.\(accountId)"
        if value.isEmpty {
            self.defaults.removeObject(forKey: key)
        } else {
            self.defaults.set(value, forKey: key)
        }
    }

    public static func registrationMonth(_ value: String?) -> (monthIndex: Int32, yearSince1900: Int32)? {
        guard let value else { return nil }
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, let month = Int32(parts[0]), let year = Int32(parts[1]),
              (1 ... 12).contains(month), (2013 ... 9999).contains(year) else { return nil }
        return (month - 1, year - 1900)
    }
}
