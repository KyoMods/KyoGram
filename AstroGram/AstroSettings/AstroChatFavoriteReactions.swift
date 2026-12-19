import Foundation

/// A display-only order for at most three existing ordinary reaction buttons.
public struct AstroChatFavoriteReactions: Codable, Equatable {
    public static let limit = 3
    public let preferred: [String]

    public init(_ preferred: [String] = []) {
        var unique = Set<String>()
        self.preferred = Array(preferred.filter { Self.isValid($0) && unique.insert($0).inserted }.prefix(Self.limit))
    }

    private enum CodingKeys: String, CodingKey { case preferred }

    public init(from decoder: Decoder) throws {
        let value = try decoder.container(keyedBy: CodingKeys.self).decode([String].self, forKey: .preferred)
        self.init(value)
    }

    public static func isValid(_ value: String) -> Bool {
        return value.utf8.count <= 32 && value.count == 1
            && value.unicodeScalars.contains { $0.value > 127 && $0.properties.isEmoji }
    }

    public func setting(_ reaction: String, enabled: Bool) -> Self? {
        guard Self.isValid(reaction) else { return nil }
        if enabled {
            if self.preferred.contains(reaction) { return self }
            guard self.preferred.count < Self.limit else { return nil }
            return Self([reaction] + self.preferred)
        } else {
            return Self(self.preferred.filter { $0 != reaction })
        }
    }

    /// Only the existing ordinary buttons that have a non-nil key move within their slots.
    /// No unavailable item is created; nil-keyed paid, premium and custom items stay at exact indices.
    public func reorderingExisting<T>(_ items: [T], eligibleKey: (T) -> String?) -> [T] {
        guard !self.preferred.isEmpty else { return items }
        let ranks = Dictionary(uniqueKeysWithValues: self.preferred.enumerated().map { ($0.element, $0.offset) })
        let slots = items.indices.compactMap { index -> (index: Int, rank: Int)? in
            guard let key = eligibleKey(items[index]) else { return nil }
            return (index, ranks[key] ?? Self.limit)
        }
        let reordered = slots.sorted {
            ($0.rank, $0.index) < ($1.rank, $1.index)
        }
        var result = items
        for (destination, source) in zip(slots, reordered) {
            result[destination.index] = items[source.index]
        }
        return result
    }
}
