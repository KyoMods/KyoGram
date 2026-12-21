/// A retiring row can receive another layout before its deletion finishes.
struct ChatMessageRemovalVisibility {
    private(set) var retiredMembers: Set<UInt32>?

    mutating func retire(members: Set<UInt32>) -> Bool {
        guard self.retiredMembers == nil, !members.isEmpty else { return false }
        self.retiredMembers = members
        return true
    }

    /// Relayout of the same stable messages does not bring deleted pixels back.
    /// A different row (including an album with surviving members) or reuse does.
    mutating func restore(replacingWith members: Set<UInt32>? = nil) -> Bool {
        guard let retiredMembers = self.retiredMembers, retiredMembers != members else { return false }
        self.retiredMembers = nil
        return true
    }
}
