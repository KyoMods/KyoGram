import TelegramCore

/// Use the same participants to build the subtitle, measure it and hide the message preview.
func chatListVisibleInputActivities<Peer, Id: Equatable>(_ activities: [(Peer, PeerInputActivity)], chatPeerId: Id?, participantId: (Peer) -> Id) -> [(Peer, PeerInputActivity)] {
    guard let chatPeerId else {
        return []
    }
    return activities.filter { peer, activity in
        switch activity {
        case .speakingInGroupCall, .seeingEmojiInteraction:
            return false
        case .interactingWithEmoji:
            return participantId(peer) == chatPeerId
        default:
            return true
        }
    }
}
