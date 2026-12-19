func astroNotificationPrivacy(isPasscodeLocked: Bool, displayName: Bool, displayPreviews: Bool, peerPreviews: Bool, isSecretChat: Bool) -> (showName: Bool, showText: Bool) {
    let showName = !isPasscodeLocked && displayName && !isSecretChat
    return (showName, showName && displayPreviews && peerPreviews)
}

func astroNotificationTitle(_ title: String, recipientAccountName: String?) -> String {
    guard let recipientAccountName, !recipientAccountName.isEmpty else { return title }
    return "\(title) → \(recipientAccountName)"
}

func astroNotificationShowsRecipient(showPreviews: Bool, accountCount: Int, hideRecipientAccount: Bool) -> Bool {
    return showPreviews && accountCount > 1 && !hideRecipientAccount
}
