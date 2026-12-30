import Foundation
import AccountContext
import KyoSettings
import PeerMessagesMediaPlaylist
import SwiftSignalKit
import TelegramCore

private enum KyoVoiceQueueRequest {
    static let load = MetaDisposable()
}

func kyoCancelPendingVoiceQueue() {
    KyoVoiceQueueRequest.load.set(nil)
}

private final class KyoVoiceQueueGate {
    private let state = Atomic<Bool?>(value: nil)
    private let updates = Promise<Bool>()
    private let observation = MetaDisposable()

    var canPlay: Bool { self.state.with { $0 == true } }
    var changes: Signal<Bool, NoError> { self.updates.get() }

    init(_ authorization: Signal<Bool, NoError>) {
        self.observation.set((authorization |> deliverOnMainQueue).startStrict(next: { [weak self] canPlay in
            guard let self else { return }
            let allowed = self.state.modify { KyoOfflineQueueSelection.authorization(previous: $0, current: canPlay) } ?? false
            self.updates.set(.single(allowed))
        }))
    }

    deinit {
        self.observation.dispose()
    }
}

func kyoCanQueueDownloadedVoice(_ params: OpenChatMessageParams) -> Bool {
    guard case .default = params.mode, let location = params.chatLocation, case let .peer(peerId) = location,
          peerId == params.message.id.peerId, !params.copyProtected,
          !params.standalone, params.playlistLocation == nil, params.chatFilterTag == nil else { return false }
    return kyoOfflineQueueFile(params.message) != nil
}

func kyoStartDownloadedVoiceQueue(_ params: OpenChatMessageParams, control: SharedMediaPlayerControlAction) -> Bool {
    guard kyoCanQueueDownloadedVoice(params), let file = kyoOfflineQueueFile(params.message) else { return false }
    let context = params.context
    guard kyoHasLocallyPlayableVoiceFile(account: context.account, file: file) else { return false }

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
    let gate = KyoVoiceQueueGate(authorization)
    let entries = kyoOfflineVoiceSnapshot(account: context.account, anchor: anchor)
    KyoVoiceQueueRequest.load.set((combineLatest(entries, gate.changes)
    |> take(1)
    |> deliverOnMainQueue).startStrict(next: { snapshot, isAuthorized in
        guard isAuthorized, gate.canPlay else { return }
        guard snapshot[anchor.id] != nil else {
            // The chosen clip may still use its usual single-message player.
            let fallback = PeerMessagesMediaPlaylist(context: context, location: .singleMessage(anchor.id), chatLocationContextHolder: nil)
            context.sharedContext.mediaManager.setPlaylist((context, fallback), type: .voice, control: control)
            return
        }
        let localMessages = kyoRevalidatedOfflineVoiceMessages(account: context.account, peerId: anchor.id.peerId, snapshot: snapshot)
        let messages = combineLatest(localMessages, gate.changes)
        |> deliverOnMainQueue
        |> map { messages, authorized -> ([EngineRawMessage], Int32, Bool) in
            return authorized && gate.canPlay ? (messages, Int32(messages.count), false) : ([], 0, false)
        }
        let location = PeerMessagesPlaylistLocation.custom(messages: messages, canReorder: false, at: anchor.id, loadMore: nil, hidePanel: false)
        // The normal player handles both Opus voice messages and round-video UI.
        let ephemeralResources = snapshot.values.map { EngineMediaResource.Id($0.snapshot.resource.id) }
        let playlist = PeerMessagesMediaPlaylist(context: context, location: location, chatLocationContextHolder: nil, kyoOfflineAuthorization: gate.changes, kyoCanPlayOffline: { gate.canPlay }, kyoEphemeralResourceIds: ephemeralResources)
        context.sharedContext.mediaManager.setPlaylist((context, playlist), type: .voice, control: control)
    }))
    return true
}
