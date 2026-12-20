import Postbox

/// Unknown or uninitialized cached state is not permission to retain a message.
public func astroHistoryAllowsPeer(transaction: Transaction, peerId: PeerId) -> Bool {
    guard let peer = transaction.getPeer(peerId), !peer.isCopyProtectionEnabled, !peer.hasSensitiveContent(platform: "ios", contentSettings: getContentSettings(transaction: transaction)) else {
        return false
    }
    let timer: CachedPeerAutoremoveTimeout
    switch peerId.namespace {
    case Namespaces.Peer.CloudUser:
        guard let user = peer as? TelegramUser, user.botInfo == nil,
              let data = transaction.getPeerCachedData(peerId: peerId) as? CachedUserData,
              !data.flags.contains(.copyProtectionEnabled), !data.flags.contains(.myCopyProtectionEnabled), !data.isBlocked else { return false }
        timer = data.autoremoveTimeout
    case Namespaces.Peer.CloudGroup:
        guard let group = peer as? TelegramGroup, group.membership == .Member,
              let data = transaction.getPeerCachedData(peerId: peerId) as? CachedGroupData else { return false }
        timer = data.autoremoveTimeout
    case Namespaces.Peer.CloudChannel:
        guard let channel = peer as? TelegramChannel, channel.participationStatus == .member,
              let data = transaction.getPeerCachedData(peerId: peerId) as? CachedChannelData else { return false }
        timer = data.autoremoveTimeout
    default:
        return false
    }
    guard case let .known(value) = timer else { return false }
    return value == nil || value?.effectiveValue == 0
}

public func astroHistoryAllowsText(_ message: Message) -> Bool {
    return message.id.namespace == Namespaces.Message.Cloud
        && !message.text.isEmpty && message.media.isEmpty
        && !message.isCopyProtected() && !message.containsSecretMedia
        && message.restrictedContentAttribute == nil
        && !message.attributes.contains(where: {
            $0 is AutoremoveTimeoutMessageAttribute || $0 is AutoclearTimeoutMessageAttribute
        })
}
