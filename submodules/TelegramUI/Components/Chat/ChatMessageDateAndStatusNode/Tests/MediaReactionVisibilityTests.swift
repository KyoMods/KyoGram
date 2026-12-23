import AstroSettings
import ChatMessageDateAndStatusNode
import Foundation
import TelegramCore
import XCTest

final class MediaReactionVisibilityTests: XCTestCase {
    func testMediaRowsDropOrdinaryButtonsButKeepSavedTagsAndTheOriginalMessage() throws {
        let suite = "KyoMediaReactions.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let options = AstroChatOptions(defaults: defaults)
        func peer(_ id: Int64) -> EnginePeer.Id {
            EnginePeer.Id(namespace: Namespaces.Peer.CloudUser, id: ._internalFromInt64Value(id))
        }
        let account = peer(500)
        func message(_ chat: EnginePeer.Id, tags: Bool) -> EngineMessage {
            let reactions = ReactionsMessageAttribute(canViewList: true, isTags: tags,
                reactions: [MessageReaction(value: .builtin("🎉"), count: 4, chosenOrder: nil)], recentPeers: [], topPeers: [])
            return EngineMessage(stableId: 1, stableVersion: 0, id: .init(peerId: chat, namespace: Namespaces.Message.Cloud, id: 1),
                globallyUniqueId: nil, groupingKey: nil, groupInfo: nil, threadId: nil, timestamp: 1000, flags: [.Incoming],
                tags: [], globalTags: [], localTags: [], customTags: [], forwardInfo: nil, author: nil, text: "", attributes: [reactions],
                media: [], peers: [:], associatedMessages: [:], associatedMessageIds: [], associatedMedia: [:],
                associatedThreadInfo: nil, associatedStories: [:])
        }
        func layout(_ message: EngineMessage, as user: EnginePeer.Id) -> ChatMediaReactionPresentation {
            ChatMediaReactionPresentation(message: message._asMessage(), accountPeerId: user, isPremium: false, forceInline: false, options: options)
        }
        let ordinary = message(peer(501), tags: false)
        let saved = message(account, tags: true)
        XCTAssertEqual(layout(ordinary, as: account).standalone?.reactions.first?.count, 4)
        options.set(.hideReactionChips, enabled: true, accountId: account.toInt64())
        let hidden = layout(ordinary, as: account)
        XCTAssertFalse(hidden.showsChips); XCTAssertNil(hidden.standalone)
        XCTAssertEqual(layout(saved, as: account).standalone?.reactions.first?.count, 4)
        XCTAssertEqual(layout(ordinary, as: peer(502)).standalone?.reactions.first?.count, 4)
        options.set(.hideReactionChips, enabled: false, accountId: account.toInt64())
        XCTAssertEqual(layout(ordinary, as: account).standalone?.reactions.first?.count, 4)
    }
}
