import Foundation
import AccountContext
import AstroSettings
import PeerMessagesMediaPlaylist
import Postbox
import SwiftSignalKit
import TelegramCore

private enum AstroVoiceQueueRequest {
    static let load = MetaDisposable()
}

func astroCancelPendingVoiceQueue() {
    AstroVoiceQueueRequest.load.set(nil)
}

private func astroQueueFile(_ message: Message) -> TelegramMediaFile? {
    guard message.id.namespace == Namespaces.Message.Cloud, message.id.peerId.namespace != Namespaces.Peer.SecretChat,
          message.threadId == nil, !message.isCopyProtected(), !message.containsSecretMedia,
          message.minAutoremoveOrClearTimeout == nil, message.paidContent == nil, message.adAttribute == nil,
          message.tags.contains(.voiceOrInstantVideo), message.media.count == 1,
          let file = message.media.first as? TelegramMediaFile, file.isVoice || file.isInstantVideo else { return nil }
    return file
}

func astroCanQueueDownloadedVoice(_ params: OpenChatMessageParams) -> Bool {
    guard case .default = params.mode, let location = params.chatLocation, case let .peer(peerId) = location,
          peerId == params.message.id.peerId, !params.copyProtected,
          !params.standalone, params.playlistLocation == nil, params.chatFilterTag == nil else { return false }
    return astroQueueFile(params.message) != nil
}

private func astroVoicePeerAllowsLocalQueue(_ transaction: Transaction, _ peerId: EnginePeer.Id) -> Bool {
    guard let peer = transaction.getPeer(peerId) else { return false }
    if let group = peer as? TelegramGroup {
        return !group.flags.contains(.copyProtectionEnabled)
    } else if let channel = peer as? TelegramChannel {
        return !channel.flags.contains(.copyProtectionEnabled)
    } else if let cached = transaction.getPeerCachedData(peerId: peerId) as? CachedUserData {
        return !cached.flags.contains(.copyProtectionEnabled) && !cached.flags.contains(.myCopyProtectionEnabled)
    }
    return peer is TelegramUser
}

private struct AstroQueuedVoice {
    let sourceId: MediaResourceId
    let snapshot: TelegramMediaFile
}

func astroStartDownloadedVoiceQueue(_ params: OpenChatMessageParams, control: SharedMediaPlayerControlAction) -> Bool {
    guard astroCanQueueDownloadedVoice(params), let file = astroQueueFile(params.message) else { return false }
    let context = params.context
    let mediaBox = context.account.postbox.mediaBox
    guard mediaBox.completedResourcePath(file.resource) != nil else { return false }

    let anchor = params.message.index
    let accountId = context.account.id
    let authorization = combineLatest(
        context.sharedContext.activeAccountContexts,
        context.sharedContext.appLockContext.isPasscodeLocked,
        context.engine.data.subscribe(TelegramEngine.EngineData.Item.Peer.CopyProtectionEnabled(id: anchor.id.peerId)),
        context.engine.data.subscribe(TelegramEngine.EngineData.Item.Peer.MyCopyProtectionEnabled(id: anchor.id.peerId))
    )
    |> map { accounts, isLocked, isCopyProtected, isMyCopyProtected in
        accounts.primary?.account.id == accountId && !isLocked && !isCopyProtected && !isMyCopyProtected
    }
    let entries = context.account.postbox.transaction { transaction -> [MessageId: AstroQueuedVoice] in
        let peerId = anchor.id.peerId
        guard astroVoicePeerAllowsLocalQueue(transaction, peerId) else { return [:] }
        let indices = [anchor] + AstroOfflineQueueSelection.newer(transaction.getMessageIndicesWithTag(peerId: peerId, threadId: nil, namespace: Namespaces.Message.Cloud, tag: .voiceOrInstantVideo), than: anchor, maximum: 60)
        var snapshot: [MessageId: AstroQueuedVoice] = [:]
        for index in indices {
            guard let message = transaction.getMessage(index.id), let file = astroQueueFile(message),
                  let path = mediaBox.completedResourcePath(file.resource), FileManager.default.isReadableFile(atPath: path) else { continue }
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
    AstroVoiceQueueRequest.load.set((combineLatest(entries, authorization |> take(1))
    |> take(1)
    |> deliverOnMainQueue).startStrict(next: { snapshot, isAuthorized in
        guard isAuthorized, snapshot[anchor.id] != nil else { return }
        let localMessages = context.account.postbox.transaction { transaction -> ([EngineRawMessage], Int32, Bool) in
            guard astroVoicePeerAllowsLocalQueue(transaction, anchor.id.peerId) else { return ([], 0, false) }
            let live = snapshot.compactMap { id, entry -> Message? in
                guard let message = transaction.getMessage(id), let file = astroQueueFile(message), file.resource.id == entry.sourceId,
                      let resource = entry.snapshot.resource as? LocalFileReferenceMediaResource,
                      FileManager.default.isReadableFile(atPath: resource.localFilePath) else { return nil }
                return message.withUpdatedMedia([entry.snapshot])
            }.sorted { $0.index > $1.index }
            return (live, Int32(live.count), false)
        }
        let messages = combineLatest(localMessages, authorization |> take(1))
        |> map { messages, authorized -> ([EngineRawMessage], Int32, Bool) in
            return authorized ? messages : ([], 0, false)
        }
        let location = PeerMessagesPlaylistLocation.custom(messages: messages, canReorder: false, at: anchor.id, loadMore: nil, hidePanel: false)
        // The normal player handles both Opus voice messages and round-video UI.
        let playlist = PeerMessagesMediaPlaylist(context: context, location: location, chatLocationContextHolder: nil, astroOfflineAuthorization: authorization)
        context.sharedContext.mediaManager.setPlaylist((context, playlist), type: .voice, control: control)
    }))
    return true
}
