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

/// Screen-local state. UIKit's completion and its alternateIconName readback
/// may arrive in either order. Never store a second icon preference.
public struct KyoAppIconSelection: Equatable {
    public private(set) var selected: KyoAppIcon?
    public private(set) var pending: KyoAppIcon?
    public private(set) var requestID = 0
    public var failed: Bool { failedRequest != nil }

    private var acceptedAwaitingReadback: KyoAppIcon?
    private var checkingRejection = false
    private var failedRequest: KyoAppIcon?

    public init(alternateName: String?) {
        self.selected = KyoAppIcon.selected(alternateName: alternateName)
    }

    public mutating func begin(_ icon: KyoAppIcon) -> Bool {
        guard pending == nil, selected != icon else { return false }
        requestID += 1
        pending = icon
        acceptedAwaitingReadback = nil
        checkingRejection = false
        failedRequest = nil
        return true
    }

    /// Returns true if the controller should schedule bounded native readbacks.
    public mutating func finish(requestID: Int, success: Bool, alternateName: String?) -> Bool {
        guard requestID == self.requestID, let requested = pending else { return false }
        let observed = KyoAppIcon.selected(alternateName: alternateName)
        if success || observed == requested {
            // A successful setAlternateIconName completion acknowledges the
            // request even when the immediate getter still has the old name.
            selected = requested
            pending = nil
            acceptedAwaitingReadback = observed == requested ? nil : requested
            checkingRejection = false
            failedRequest = nil
            return acceptedAwaitingReadback != nil
        }

        // Even a reported error can race a successful SpringBoard update.
        // Leave the request pending until readback settles; do not flash an error.
        checkingRejection = true
        return true
    }

    /// A delayed readback belongs only to its own request.
    public mutating func reconcile(requestID: Int, alternateName: String?, final: Bool) {
        guard requestID == self.requestID else { return }
        // Give the getter a short grace period, not permanent authority to
        // ignore later system/external changes. A mismatch alone is never an error.
        if final { acceptedAwaitingReadback = nil }
        refresh(alternateName: alternateName)
        if final, checkingRejection, let requested = pending {
            pending = nil
            checkingRejection = false
            failedRequest = requested
        }
    }

    public mutating func refresh(alternateName: String?) {
        let observed = KyoAppIcon.selected(alternateName: alternateName)
        if checkingRejection, let requested = pending, observed == requested {
            pending = nil
            checkingRejection = false
            acceptedAwaitingReadback = nil
            failedRequest = nil
        }
        if let accepted = acceptedAwaitingReadback {
            guard observed == accepted else { return }
            acceptedAwaitingReadback = nil
        }
        selected = observed
        // Returning from the system alert can produce a late confirmation,
        // even after a genuine-looking rejection. Don't leave a stale footer.
        if observed == failedRequest { failedRequest = nil }
    }
}
