import Foundation

public enum AstroLocalRoute: String {
    public static let scheme = "kyogram"

    public static func acceptsScheme(_ candidate: String?) -> Bool {
        guard let candidate else { return false }
        switch candidate.lowercased() {
        case Self.scheme, "astrogram": return true
        default: return false
        }
    }

    case settings
    case chatList = "chat-list"
    case profile
    case power
    case history

    public init?(components: URLComponents) {
        guard Self.acceptsScheme(components.scheme),
              components.user == nil,
              components.password == nil,
              components.port == nil,
              components.percentEncodedQuery == nil,
              components.percentEncodedFragment == nil,
              components.percentEncodedPath.isEmpty || components.percentEncodedPath == "/",
              let host = components.host,
              components.percentEncodedHost == host else { return nil }
        self.init(rawValue: host.lowercased())
    }

    public init?(url: String) {
        guard let components = URLComponents(string: url) else { return nil }
        self.init(components: components)
    }
}
