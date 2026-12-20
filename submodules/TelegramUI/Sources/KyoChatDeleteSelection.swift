// Decisions are based on the transitioning history, never on a reusable view's index.
enum KyoChatDeleteSelection {
    static func matchedIds(members: Set<UInt32>, confirmed: Set<UInt32>, remaining: Set<UInt32>) -> Set<UInt32> {
        // Do not hide a surviving member when Telegram rebuilds an album row.
        guard members.isDisjoint(with: remaining) else { return [] }
        return members.intersection(confirmed)
    }

    static func timerJustExpired(deadline: Int32, now: Int32) -> Bool {
        let age = Int64(now) - Int64(deadline)
        return (-1 ... 2).contains(age)
    }
}
