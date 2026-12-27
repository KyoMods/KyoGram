// Names are stable bundle identifiers; nil is the primary icon in UIKit.
public enum KyoAppIcon: String, CaseIterable {
    case classic = "KyoGramClassic"
    case oled = "KyoGramOLED"
    case frost = "KyoGramFrost"
    case sunset = "KyoGramSunset"
    case spring = "KyoGramSpring"
    case summer = "KyoGramSummer"
    case autumn = "KyoGramAutumn"
    case halloween = "KyoGramHalloween"
    case christmas = "KyoGramChristmas"
    case telegram = "BlueIcon"

    public var alternateName: String? { self == .classic ? nil : rawValue }
    public var variantName: String { self == .telegram ? "Telegram" : String(rawValue.dropFirst("KyoGram".count)) }

    /// Bindings may list alternates only: the primary is implicit in UIKit.
    /// No available names means icon changes are not supported in this host.
    public static func offered(registeredNames: [String]) -> [Self] {
        let registered = Set(registeredNames)
        guard !registered.isEmpty else { return [] }
        return allCases.filter { $0 == .classic || registered.contains($0.rawValue) }
    }

    public static func selected(alternateName: String?) -> Self? {
        guard let alternateName else { return .classic }
        return allCases.first { $0.alternateName == alternateName }
    }
}

/// Keep the checkmark on UIKit's actual choice, including when a legacy
/// alternate is selected or iOS rejects a change. Do not write a second default.
public struct KyoAppIconSelection: Equatable {
    public private(set) var selected: KyoAppIcon?
    public private(set) var pending: KyoAppIcon?
    public private(set) var failed = false

    public init(alternateName: String?) {
        self.selected = KyoAppIcon.selected(alternateName: alternateName)
    }

    public mutating func begin(_ icon: KyoAppIcon) -> Bool {
        guard pending == nil, selected != icon else { return false }
        pending = icon
        failed = false
        return true
    }

    public mutating func finish(success: Bool, alternateName: String?) {
        let requested = pending
        pending = nil
        selected = KyoAppIcon.selected(alternateName: alternateName)
        failed = !success || selected != requested
    }

    public mutating func refresh(alternateName: String?) {
        selected = KyoAppIcon.selected(alternateName: alternateName)
    }
}
