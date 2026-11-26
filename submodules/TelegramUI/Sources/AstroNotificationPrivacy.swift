func astroNotificationPrivacy(isPasscodeLocked: Bool, displayName: Bool, displayPreviews: Bool, peerPreviews: Bool, isSecretChat: Bool) -> (showName: Bool, showText: Bool) {
    let showName = !isPasscodeLocked && displayName && !isSecretChat
    return (showName, showName && displayPreviews && peerPreviews)
}
