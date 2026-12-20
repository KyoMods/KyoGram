import Foundation
import AstroSettings
import Postbox
import SwiftSignalKit

// The fork's local-only read transactions stay next to the underlying data APIs.
// UI callers cannot obtain a transaction or bypass the checks for each feature.

private func astroEligibleDevicePinIndex(_ transaction: Transaction, peerId: PeerId) -> ChatListIndex? {
    guard !peerId.isRepliesOrVerificationCodes,
          astroHistoryAllowsPeer(transaction: transaction, peerId: peerId),
          let (group, index) = transaction.getPeerChatListIndex(peerId),
          group == .root else {
        return nil
    }
    return index
}

public func astroCanAddDevicePin(account: Account, peerId: EnginePeer.Id) -> Signal<Bool, NoError> {
    return account.postbox.transaction { transaction in
        guard let index = astroEligibleDevicePinIndex(transaction, peerId: peerId) else { return false }
        return index.pinningIndex == nil
    }
}

public func astroDevicePinChatItems(account: Account, references: [Int64]) -> Signal<[EngineChatList.Item], NoError> {
    guard !references.isEmpty else { return .single([]) }
    let peerIds = references.map { PeerId($0) }
    let predicate = ChatListFilterPredicate(includePeerIds: [], excludePeerIds: [], pinnedPeerIds: peerIds, messageCounterKind: nil, includeAdditionalPeerGroupIds: [], include: { _, _, _, _, _ in
        return false
    })
    return account.viewTracker.tailChatListView(groupId: .root, filterPredicate: predicate, count: peerIds.count)
    |> mapToSignal { view, _ -> Signal<[EngineChatList.Item], NoError> in
        let candidates = EngineChatList(view, accountPeerId: account.peerId).items
        return account.postbox.transaction { transaction in
            var eligible: [Int64: (EngineChatList.Item, ChatListIndex)] = [:]
            var serverPinned = Set<Int64>()
            for item in candidates {
                let peerId = item.renderedPeer.peerId
                guard case .chatList = item.id, let realIndex = astroEligibleDevicePinIndex(transaction, peerId: peerId) else { continue }
                let id = peerId.toInt64()
                eligible[id] = (item, realIndex)
                if realIndex.pinningIndex != nil { serverPinned.insert(id) }
            }
            let order = AstroDeviceChatPins.displayOrder(references: references, eligible: Set(eligible.keys), serverPinned: serverPinned)
            return order.compactMap { id -> EngineChatList.Item? in
                guard let (item, index) = eligible[id] else { return nil }
                return EngineChatList.Item(
                    id: item.id, index: .chatList(index), messages: item.messages, readCounters: item.readCounters,
                    isMuted: item.isMuted, draft: item.draft, threadData: item.threadData, renderedPeer: item.renderedPeer,
                    presence: item.presence, hasUnseenMentions: item.hasUnseenMentions, hasUnseenReactions: item.hasUnseenReactions,
                    hasUnseenPollVotes: item.hasUnseenPollVotes, forumTopicData: item.forumTopicData, topForumTopicItems: item.topForumTopicItems,
                    hasFailed: item.hasFailed, isContact: item.isContact, autoremoveTimeout: item.autoremoveTimeout, storyStats: item.storyStats,
                    displayAsTopicList: item.displayAsTopicList, isPremiumRequiredToMessage: item.isPremiumRequiredToMessage,
                    mediaDraftContentType: item.mediaDraftContentType, isSpam: item.isSpam
                )
            }
        }
    }
}

public func astroLoadOwnTextExportCandidates(account: Account, peerId: EnginePeer.Id, ids: [EngineMessage.Id]) -> Signal<[EngineRawMessage]?, NoError> {
    guard !ids.isEmpty, ids.allSatisfy({ $0.peerId == peerId }) else { return .single(nil) }
    return account.postbox.transaction { transaction -> [Message]? in
        guard let peer = transaction.getPeer(peerId) as? TelegramUser, peer.id == peerId,
              !peer.isDeleted, peer.botInfo == nil, peer.restrictionInfo == nil,
              let cached = transaction.getPeerCachedData(peerId: peerId) as? CachedUserData,
              !cached.isBlocked, !cached.flags.contains(.copyProtectionEnabled), !cached.flags.contains(.myCopyProtectionEnabled),
              case .known(nil) = cached.autoremoveTimeout else {
            return nil
        }
        return ids.compactMap { transaction.getMessage($0) }
    }
}

public func astroPrunePreviewCache(account: Account, due: Set<AstroPreviewCleanupCategory>, olderThan cutoff: Date) -> Signal<Int, NoError> {
    let categories = Set(due.map { category -> MediaBoxDerivedPreviewCategory in
        switch category {
        case .videoFirstFrames: return .videoFirstFrames
        case .stickerFirstFrames: return .stickerFirstFrames
        }
    })
    return account.postbox.mediaBox.pruneRegenerablePreviewCache(categories: categories, olderThan: cutoff)
}

public func astroOfflineQueueFile(_ message: EngineRawMessage) -> TelegramMediaFile? {
    guard message.id.namespace == Namespaces.Message.Cloud, message.id.peerId.namespace != Namespaces.Peer.SecretChat,
          message.threadId == nil, !message.isCopyProtected(), !message.containsSecretMedia,
          message.minAutoremoveOrClearTimeout == nil, message.paidContent == nil, message.adAttribute == nil,
          message.tags.contains(.voiceOrInstantVideo), message.media.count == 1,
          let file = message.media.first as? TelegramMediaFile, file.isVoice || file.isInstantVideo else { return nil }
    return file
}

private func astroVoicePeerAllowsLocalQueue(_ transaction: Transaction, _ peerId: EnginePeer.Id, accountPeerId: EnginePeer.Id) -> Bool {
    guard let peer = transaction.getPeer(peerId) else { return false }
    if let group = peer as? TelegramGroup {
        return !group.flags.contains(.copyProtectionEnabled)
    } else if let channel = peer as? TelegramChannel {
        return !channel.flags.contains(.copyProtectionEnabled)
    } else if let cached = transaction.getPeerCachedData(peerId: peerId) as? CachedUserData {
        return !cached.flags.contains(.copyProtectionEnabled) && !cached.flags.contains(.myCopyProtectionEnabled)
    }
    return peer is TelegramUser && peerId == accountPeerId
}

public struct AstroQueuedVoice {
    fileprivate let sourceId: MediaResourceId
    public let snapshot: TelegramMediaFile
}

private func astroPlainVoiceResourcePath(mediaBox: MediaBox, file: TelegramMediaFile) -> String? {
    guard let path = mediaBox.completedResourceStoragePath(file.resource),
          FileManager.default.isReadableFile(atPath: path), !MediaBoxContent.isEncrypted(path: path) else {
        return nil
    }
    return path
}

public func astroHasLocallyPlayableVoiceFile(account: Account, file: TelegramMediaFile) -> Bool {
    // The local-reference playlist only understands plain file paths. Let the
    // normal player handle protected-at-rest resources through its existing reader.
    return astroPlainVoiceResourcePath(mediaBox: account.postbox.mediaBox, file: file) != nil
}

public func astroOfflineVoiceSnapshot(account: Account, anchor: EngineMessage.Index) -> Signal<[EngineMessage.Id: AstroQueuedVoice], NoError> {
    let mediaBox = account.postbox.mediaBox
    return account.postbox.transaction { transaction -> [MessageId: AstroQueuedVoice] in
        let peerId = anchor.id.peerId
        guard astroVoicePeerAllowsLocalQueue(transaction, peerId, accountPeerId: account.peerId) else { return [:] }
        let nearby = transaction.getMessages(peerId: peerId, namespace: Namespaces.Message.Cloud, from: anchor, includeFrom: false, to: .upperBound(peerId: peerId, namespace: Namespaces.Message.Cloud), limit: 400)
        let indices = [anchor] + AstroOfflineQueueSelection.newer(nearby.filter { $0.tags.contains(.voiceOrInstantVideo) }.map(\.index), than: anchor, maximum: 60)
        var snapshot: [MessageId: AstroQueuedVoice] = [:]
        for index in indices {
            guard let message = transaction.getMessage(index.id), let file = astroOfflineQueueFile(message),
                  let path = astroPlainVoiceResourcePath(mediaBox: mediaBox, file: file) else { continue }
            // Only a local immutable descriptor is passed to the stock player, never a cloud reference.
            let resource = LocalFileReferenceMediaResource(localFilePath: path, randomId: Int64.random(in: Int64.min ... Int64.max), size: file.size)
            let localFile = TelegramMediaFile(fileId: EngineMedia.Id(namespace: Namespaces.Media.LocalFile, id: Int64.random(in: Int64.min ... Int64.max)), partialReference: nil, resource: resource, previewRepresentations: [], videoThumbnails: [], immediateThumbnailData: nil, mimeType: file.mimeType, size: file.size, attributes: file.attributes, alternativeRepresentations: [])
            snapshot[index.id] = AstroQueuedVoice(sourceId: file.resource.id, snapshot: localFile)
            if snapshot.count == 16 {
                break
            }
        }
        return snapshot
    }
}

public func astroRevalidatedOfflineVoiceMessages(account: Account, peerId: EnginePeer.Id, snapshot: [EngineMessage.Id: AstroQueuedVoice]) -> Signal<[EngineRawMessage], NoError> {
    return account.postbox.transaction { transaction -> [EngineRawMessage] in
        guard astroVoicePeerAllowsLocalQueue(transaction, peerId, accountPeerId: account.peerId) else { return [] }
        let live = snapshot.compactMap { id, entry -> Message? in
            guard id.peerId == peerId, let message = transaction.getMessage(id), let file = astroOfflineQueueFile(message), file.resource.id == entry.sourceId,
                  let resource = entry.snapshot.resource as? LocalFileReferenceMediaResource,
                  FileManager.default.isReadableFile(atPath: resource.localFilePath),
                  !MediaBoxContent.isEncrypted(path: resource.localFilePath) else { return nil }
            return message.withUpdatedMedia([entry.snapshot])
        }.sorted { $0.index > $1.index }
        return live
    }
}
