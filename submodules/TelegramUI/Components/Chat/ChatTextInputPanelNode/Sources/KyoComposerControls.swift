import Foundation

// These are UI decisions only. Neither preference changes the message's sending identity.
enum KyoComposerControls {
    enum RightAccessoryKind: Equatable {
        case empty
        case stars
        case liveMicrophone
    }

    /// The panel lays out Stars and the live mic in distinct slots, independent of which
    /// API parameter supplied them. An explicit empty slot keeps its original meaning.
    static func rightAccessorySlots(primary: RightAccessoryKind?, secondary: RightAccessoryKind?) -> (primary: Int?, secondary: Int?) {
        let kinds = [primary, secondary]
        return (kinds.firstIndex(of: .stars) ?? (primary == .empty ? 0 : nil),
                kinds.firstIndex(of: .liveMicrophone) ?? (secondary == .empty ? 1 : nil))
    }

    /// Re-evaluate on every update of a reused panel. An explicit empty primary
    /// suppresses the native cluster, but neither empty slot takes up any width.
    static func accessoryLayout(primary: RightAccessoryKind?, secondary: RightAccessoryKind?) -> (hideNativeCluster: Bool, reservesWidth: Bool) {
        let showsStars = primary == .stars
        let showsLiveMicrophone = secondary == .liveMicrophone
        return (primary != nil, showsStars || showsLiveMicrophone)
    }

    static func auxiliaryTrailingInset(liveMicrophoneWidth: CGFloat?, starsWidth: CGFloat?) -> CGFloat? {
        guard liveMicrophoneWidth != nil || starsWidth != nil else { return nil }
        let interControlSpacing: CGFloat = liveMicrophoneWidth != nil && starsWidth != nil ? 6.0 : 0.0
        return 14.0 + (liveMicrophoneWidth ?? 0.0) + (starsWidth ?? 0.0) + interControlSpacing
    }

    static func reclaimsRecorderSlot(hideRecorder: Bool, recording: Bool, mediaKeyboard: Bool, stopStreaming: Bool, anotherAction: Bool) -> Bool {
        return hideRecorder && !recording && !mediaKeyboard && !stopStreaming && !anotherAction
    }

    // The native trailing mic has a 40 pt touch target and 6 pt of spacing on top of
    // the default 8 pt margin. Don't reserve that slot when the sole action is hidden.
    static func fieldTrailingInset(ordinaryMargin: CGFloat, reclaimRecorderSlot: Bool) -> CGFloat {
        return reclaimRecorderSlot ? ordinaryMargin : 54.0
    }

    static func hidesPersonalSender(accountIsAvailable: Bool, selectedIsAccount: Bool?, defaultLooksPersonal: Bool, preserveRoleChoice: Bool) -> Bool {
        return accountIsAvailable && !preserveRoleChoice && (selectedIsAccount ?? defaultLooksPersonal)
    }
}
