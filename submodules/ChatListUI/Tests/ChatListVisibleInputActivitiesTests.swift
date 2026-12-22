import XCTest
import TelegramCore
import Postbox
@testable import ChatListUI

final class ChatListVisibleInputActivitiesTests: XCTestCase {
    private func participants(_ activities: [(Int, PeerInputActivity)], chat: Int? = 20) -> [Int] {
        return chatListVisibleInputActivities(activities, chatPeerId: chat, participantId: { $0 }).map { $0.0 }
    }

    func testEmojiViewerIsNotReportedAsAnotherTypingParticipant() {
        let events: [(Int, PeerInputActivity)] = [(1, .seeingEmojiInteraction(emoticon: "🎉")), (2, .typingText), (3, .recordingVoice)]
        XCTAssertEqual(self.participants(events), [2, 3])
        XCTAssertEqual(self.participants(Array(events.prefix(2))), [2])
        XCTAssertTrue(self.participants(Array(events.prefix(1))).isEmpty)
    }

    func testMissingChatIdentifierDoesNotSuppressMessagePreview() {
        XCTAssertTrue(self.participants([(1, .typingText)], chat: nil).isEmpty)
    }

    func testDirectEmojiInteractionDiffersFromWatchingAndGroupActivity() {
        let peer = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(20))
        let tap: PeerInputActivity = .interactingWithEmoji(emoticon: "🎉", messageId: MessageId(peerId: peer, namespace: Namespaces.Message.Cloud, id: 1), interaction: nil)
        XCTAssertEqual(self.participants([(20, tap), (1, tap), (2, .speakingInGroupCall(timestamp: 5))]), [20])
        XCTAssertTrue(self.participants([(20, .seeingEmojiInteraction(emoticon: "🎉"))]).isEmpty)
    }
}
