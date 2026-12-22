/// Main-thread handoff from a live history update to a visible, rendered text node.
/// A deferred CoreList layout may construct the view after the transaction callback.
public struct KyoTextArrivalWindow<ID: Hashable> {
    private var entries: [(id: ID, expires: Double)] = []

    public init() {}

    public var hasPending: Bool { !self.entries.isEmpty }

    /// The empty live window can anchor its first message to the newest edge.
    /// Navigating to a past message is different and must never create an arrival.
    public static func allowsArrivalDuringScroll(scrolledToIndex: Bool, automaticEndAfterEmptyHistory: Bool) -> Bool {
        !scrolledToIndex || automaticEndAfterEmptyHistory
    }

    public static func isNewer<Index: Comparable>(_ id: ID, at index: Index, previousIds: Set<ID>, previousNewest: Index?) -> Bool {
        !previousIds.contains(id) && (previousNewest.map { index > $0 } ?? true)
    }

    public mutating func record(_ ids: [ID], now: Double) {
        self.entries.removeAll { $0.expires <= now }
        for id in ids.suffix(64) {
            self.entries.removeAll { $0.id == id }
            self.entries.append((id, now + 1.0))
        }
        if self.entries.count > 64 {
            self.entries.removeFirst(self.entries.count - 64)
        }
    }

    public mutating func consume(_ id: ID, now: Double) -> Bool {
        self.entries.removeAll { $0.expires <= now }
        guard let index = self.entries.firstIndex(where: { $0.id == id }) else { return false }
        self.entries.remove(at: index)
        return true
    }

    public mutating func reset() {
        self.entries.removeAll(keepingCapacity: true)
    }
}

/// MessageIndex orders equal timestamps by namespace before message id. An
/// unacknowledged local send therefore sorts after every cloud reply in the
/// same second. It still bounds older timestamps, but is not a server id.
public struct KyoTextArrivalFrontier<Index: Comparable> {
    private var newest: Index?
    private var newestWithoutPendingSend: Index?

    public init() {}

    public mutating func include(_ index: Index, pendingLocalSend: Bool) {
        if self.newest.map({ index > $0 }) ?? true {
            self.newest = index
        }
        if !pendingLocalSend && (self.newestWithoutPendingSend.map({ index > $0 }) ?? true) {
            self.newestWithoutPendingSend = index
        }
    }

    public func watermark(for candidate: Index, isCloud: Bool, timestamp: (Index) -> Int32) -> Index? {
        if isCloud, let newest = self.newest, timestamp(newest) == timestamp(candidate) {
            return self.newestWithoutPendingSend
        }
        return self.newest
    }
}
