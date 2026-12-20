import Foundation

// These are UI decisions only. Neither preference changes the message's sending identity.
enum KyoComposerControls {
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
