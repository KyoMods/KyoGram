import Foundation
import UIKit
import Display
import AsyncDisplayKit
import ComponentFlow
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import TelegramUIPreferences
import AccountContext
import DirectionalPanGesture
import ChatPresentationInterfaceState
import ChatControllerInteraction
import ContextUI
import UndoUI
import ChatHistoryEntry
import MultilineTextComponent
import GlassControls
import PhotoResources
import InstantPageUI
import KyoSettings // KYOGRAM

final class OverlayAudioPlayerControllerNode: ViewControllerTracingNode, ASGestureRecognizerDelegate {
    let ready = Promise<Bool>()
    
    private let context: AccountContext
    
    private let source: ChatHistoryListSource
    private let chatLocation: ChatLocation
    private var presentationData: PresentationData
    private let type: MediaManagerPlayerType
    private let kyoFullScreenMusic: Bool
    // KYOGRAM: Apple Music style Now Playing player mode.
    private let kyoAppleMusicUI: Bool
    private var kyoAppleMusicView: KyoAppleMusicPlayerView?
    private let kyoAppleMusicBackButton = HighlightableButtonNode()
    private let kyoAppleMusicShuffleButton = HighlightableButtonNode()
    private let kyoAppleMusicRepeatButton = HighlightableButtonNode()
    private var kyoAppleMusicShowingQueue = false
    private let kyoAppleMusicDisposable = MetaDisposable()
    private let kyoAppleMusicArtworkDisposable = MetaDisposable()
    private var kyoAppleMusicLastArtwork: SharedMediaPlaybackAlbumArt?
    private var kyoAppleMusicTrackKey = ""
    private var kyoAppleMusicCurrentTitle: String?
    private var kyoAppleMusicCurrentPerformer: String?
    private var kyoAppleMusicCurrentDuration: Double = 0.0
    private var kyoAppleMusicHasTelegramArt = false
    private var kyoAppleMusicOrder: MusicPlaybackSettingsOrder = .regular
    private var kyoAppleMusicLooping: MusicPlaybackSettingsLooping = .none
    private var kyoAppleMusicRate: AudioPlaybackRate = .x1
    private var kyoAppleMusicPerformer: String?
    private var kyoAppleMusicSavedState: Bool?
    private var kyoAppleMusicLastState: KyoAppleMusicPlayerState?
    private var kyoAppleMusicSettingsObserver: NSObjectProtocol?
    private let requestDismiss: () -> Void
    private let requestShare: (ShareControllerSubject) -> Void
    private let requestSearchByArtist: (String) -> Void
    private let requestAdd: () -> Void
    private let playlistLocation: SharedMediaPlaylistLocation?
    private let isGlobalSearch: Bool
    
    private let controllerInteraction: ChatControllerInteraction
    
    private var currentIsReversed: Bool
    
    private let dimNode: ASDisplayNode
    private let containerContainingNode: ASDisplayNode
    private let contentNode: ASDisplayNode
    private let controlsNode: OverlayAudioPlayerControlsNode
    private let historyBackgroundNode: ASDisplayNode
    private let historyBackgroundContentNode: ASDisplayNode
    private let historyFrameNode: SparseNode
    private let historyFrameLeftOverlayNode: ASDisplayNode
    private let historyFrameRightOverlayNode: ASDisplayNode
    private let historyFrameTopOverlayClipNode: ASDisplayNode
    private let historyFrameTopOverlayNode: ASDisplayNode
    private let historyFrameTopMaskNode: ASImageNode
    private let collapseNode: HighlightableButtonNode
    private let kyoMusicCloseButton = HighlightableButtonNode()
    private let collapseAccessibilityNode: AccessibilityAreaNode
    private let headerButtons = ComponentView<Empty>()
    private let title = ComponentView<Empty>()
    
    private var floatingHeaderOffset: CGFloat?
    private var historyContentOffset: CGFloat = 0.0
    private var hasAnyHistoryMessages: Bool?
    private var historyNode: ChatHistoryListNodeImpl
    private var replacementHistoryNode: ChatHistoryListNodeImpl?
    private var replacementHistoryNodeFloatingOffset: CGFloat?
    
    private var currentAlbumArt: (FileMediaReference, SharedMediaPlaybackAlbumArt)?
    private let albumArtBackground: UIVisualEffectView
    private let albumArtNode = TransformImageNode()
    
    private var saveMediaDisposable: MetaDisposable?
    
    private var validLayout: ContainerViewLayout?
    private var containerUsesCornerRadii = false
    
    private var presentationDataDisposable: Disposable?
    private let replacementHistoryNodeReadyDisposable = MetaDisposable()
    
    private let getParentController: () -> ViewController?
        
    private var dataDisposable: Disposable?
    private var savedIdsPromise = Promise<Set<Int64>?>()
    private var savedIds: Set<Int64>?
    private var peer: EnginePeer?
    
    private var copyProtectionEnabled = false
        
    init(
        context: AccountContext,
        chatLocation: ChatLocation,
        type: MediaManagerPlayerType,
        initialMessageId: EngineMessage.Id,
        initialOrder: MusicPlaybackSettingsOrder,
        playlistLocation: SharedMediaPlaylistLocation?,
        requestDismiss: @escaping () -> Void,
        requestShare: @escaping (ShareControllerSubject) -> Void,
        requestSearchByArtist: @escaping (String) -> Void,
        requestAdd: @escaping () -> Void,
        getParentController: @escaping () -> ViewController?
    ) {
        self.context = context
        self.chatLocation = chatLocation
        self.presentationData = context.sharedContext.currentPresentationData.with { $0 }
        self.type = type
        if case .music = type {
            let mediaSettings = KyoMediaSettings()
            self.kyoAppleMusicUI = mediaSettings.appleMusicPlayerUI
            self.kyoFullScreenMusic = self.kyoAppleMusicUI ? false : mediaSettings.fullScreenMusicPlayer
        } else {
            self.kyoAppleMusicUI = false
            self.kyoFullScreenMusic = false
        }
        self.requestDismiss = requestDismiss
        self.requestShare = requestShare
        self.requestSearchByArtist = requestSearchByArtist
        self.requestAdd = requestAdd
        self.playlistLocation = playlistLocation
        self.getParentController = getParentController
        
        if let playlistLocation = playlistLocation as? PeerMessagesPlaylistLocation, case let .custom(messages, canReorder, at, loadMore, _) = playlistLocation.effectiveLocation(context: context) {
            // Preserved as-is: every existing `.custom` location reaching here is saved music
            // (`.savedMusic` is rewritten into `.custom` by effectiveLocation). The rich-message
            // branch below passes false, because its rows are not saved music.
            let isSavedMusic = true
            self.source = .custom(messages: messages, messageId: at, quote: nil, isSavedMusic: isSavedMusic, canReorder: canReorder, richMessageId: nil, loadMore: loadMore)
            self.isGlobalSearch = false
        } else if let instantPageLocation = playlistLocation as? InstantPagePlaylistLocation, let richMessageId = instantPageLocation.messageId, !instantPageLocation.tracks.isEmpty {
            // A rich message holds several audio files but is ONE message, so the default
            // music-tagged history list renders it as a single row. Build the queue from the
            // playing playlist's own tracks instead: one synthesized row per track, whose Local
            // id IS the InstantPageMedia.index, so a row maps back to a playlist item exactly.
            //
            // These messages are DISPLAY-ONLY. Playback stays on InstantPageMediaPlaylist, which
            // carries a real messageReference and so revalidates file references; a synthesized
            // Local message could not.
            var queueMessages: [EngineRawMessage] = []
            for track in instantPageLocation.tracks {
                let syntheticId = Int32(clamping: track.index)
                queueMessages.append(EngineRawMessage(stableId: UInt32(clamping: track.index), stableVersion: 0, id: EngineMessage.Id(peerId: richMessageId.peerId, namespace: Namespaces.Message.Local, id: syntheticId), globallyUniqueId: nil, groupingKey: nil, groupInfo: nil, threadId: nil, timestamp: 0, flags: [], tags: [.music], globalTags: [], localTags: [], customTags: [], forwardInfo: nil, author: nil, text: "", attributes: [], media: [track.file], peers: EngineSimpleDictionary(), associatedMessages: EngineSimpleDictionary(), associatedMessageIds: [], associatedMedia: [:], associatedThreadInfo: nil, associatedStories: [:]))
            }
            // Pass document order as-is. ChatHistoryListNode's `.custom` handling reverses the
            // array and the list then renders bottom-up, and the two together land on document
            // order on screen — pre-reversing here displayed the tracks backwards.
            //
            // This only affects DISPLAY. Next/Previous are driven by InstantPageMediaPlaylist
            // walking its own items, never by these rows, so the two cannot disagree.
            // Note the inversion is deliberately applied here rather than in the shared `.custom`
            // handling, which saved music also uses and which is correct for it today.
            self.source = .custom(messages: .single((queueMessages, Int32(queueMessages.count), false)), messageId: initialMessageId, quote: nil, isSavedMusic: false, canReorder: false, richMessageId: richMessageId, loadMore: nil)
            self.isGlobalSearch = false
        } else {
            self.source = .default
            self.isGlobalSearch = false
        }
        
        if case .regular = initialOrder {
            self.currentIsReversed = false
        } else {
            self.currentIsReversed = true
        }
        
        var openMessageImpl: ((EngineMessage.Id) -> Bool)?
        var openMessageContextMenuImpl: ((EngineRawMessage, ASDisplayNode, CGRect, Any?) -> Void)?
        self.controllerInteraction = ChatControllerInteraction(openMessage: { message, _ in
            if let openMessageImpl = openMessageImpl {
                return openMessageImpl(message.id)
            } else {
                return false
            }
        }, openPeer: { _, _, _, _ in
        }, openPeerMention: { _, _ in
        }, openMessageContextMenu: { message, _, node, rect, gesture, _ in
            openMessageContextMenuImpl?(message, node, rect, gesture)
        }, openMessageReactionContextMenu: { _, _, _, _ in
        }, updateMessageReaction: { _, _, _, _ in
        }, activateMessagePinch: { _ in
        }, openMessageContextActions: { _, _, _, _ in
        }, navigateToMessage: { _, _, _ in
        }, navigateToMessageStandalone: { _ in
        }, navigateToThreadMessage: { _, _, _ in
        }, tapMessage: nil, clickThroughMessage: { _, _ in
        }, toggleMessagesSelection: { _, _ in
        }, sendCurrentMessage: { _, _ in
        }, sendMessage: { _, _ in
        }, sendSticker: { _, _, _, _, _, _, _, _, _ in
            return false
        }, sendEmoji: { _, _, _ in
        }, sendGif: { _, _, _, _, _ in
            return false
        }, sendBotContextResultAsGif: { _, _, _, _, _, _ in
            return false
        }, editGif: { _, _ in
        }, requestMessageActionCallback: { _, _, _, _, _ in
        }, requestMessageActionUrlAuth: { _, _ in
        }, activateSwitchInline: { _, _, _ in
        }, openUrl: { _ in
        }, openExternalInstantPage: { _ in
        }, shareCurrentLocation: { _ in
        }, shareAccountContact: { _ in
        }, sendBotCommand: { _, _ in
        }, openInstantPage: { _, _ in
        }, openWallpaper: { _ in
        }, openTheme: {_ in 
        }, openHashtag: { _, _ in
        }, updateInputState: { _ in
        }, updateInputMode: { _ in
        }, updatePresentationState: { _ in
        }, openMessageShareMenu: { _ in
        }, presentController: { _, _ in
        }, presentControllerInCurrent: { _, _ in
        }, navigationController: {
            return nil
        }, chatControllerNode: {
            return nil
        }, presentGlobalOverlayController: { _, _ in
        }, callPeer: { _, _ in
        }, openConferenceCall: { _ in
        }, longTap: { _, _ in
        }, todoItemLongTap: { _, _ in
        }, pollOptionLongTap: { _, _ in
        }, openCheckoutOrReceipt: { _, _ in
        }, openSearch: {
        }, setupReply: { _ in
        }, canSetupReply: { _ in
            return .none
        }, canSendMessages: {
            return false
        }, navigateToFirstDateMessage: { _, _ in
        }, requestRedeliveryOfFailedMessages: { _ in
        }, addContact: { _ in   
        }, rateCall: { _, _, _ in
        }, requestSelectMessagePollOptions: { _, _ in
        }, requestAddMessagePollOption: { _, _, _, _, _ in
        }, requestOpenMessagePollResults: { _, _ in
        }, openAppStorePage: {
        }, displayMessageTooltip: { _, _, _, _, _ in
        }, seekToTimecode: { _, _, _ in    
        }, scheduleCurrentMessage: { _ in
        }, sendScheduledMessagesNow: { _ in
        }, editScheduledMessagesTime: { _ in
        }, performTextSelectionAction: { _, _, _, _, _ in
        }, displayImportedMessageTooltip: { _ in
        }, displaySwipeToReplyHint: {
        }, dismissReplyMarkupMessage: { _ in
        }, openMessagePollResults: { _, _ in
        }, openPollCreation: { _, _ in
        }, openPollMedia: { _, _ in
        }, displayPollSolution: { _, _ in
        }, displayPsa: { _, _ in
        }, displayDiceTooltip: { _ in
        }, animateDiceSuccess: { _, _ in
        }, displayPremiumStickerTooltip: { _, _ in
        }, displayEmojiPackTooltip: { _, _ in
        }, openPeerContextMenu: { _, _, _, _, _ in
        }, openMessageReplies: { _, _, _ in
        }, openReplyThreadOriginalMessage: { _ in
        }, openMessageStats: { _ in
        }, editMessageMedia: { _, _ in
        }, copyText: { _ in
        }, displayUndo: { _ in
        }, isAnimatingMessage: { _ in
            return false
        }, getMessageTransitionNode: {
            return nil
        }, updateChoosingSticker: { _ in
        }, commitEmojiInteraction: { _, _, _, _ in
        }, openLargeEmojiInfo: { _, _, _ in
        }, openJoinLink: { _ in
        }, openWebView: { _, _, _, _, _ in
        }, activateAdAction: { _, _, _, _ in
        }, adContextAction: { _, _, _ in
        }, removeAd: { _ in
        }, openRequestedPeerSelection: { _, _, _, _ in
        }, saveMediaToFiles: { _ in
        }, openNoAdsDemo: {
        }, openAdsInfo: {
        }, displayGiveawayParticipationStatus: { _ in
        }, openPremiumStatusInfo: { _, _, _, _ in
        }, openRecommendedChannelContextMenu: { _, _, _ in
        }, openGroupBoostInfo: { _, _ in
        }, openStickerEditor: {
        }, openAgeRestrictedMessageMedia: { _, _ in
        }, playMessageEffect: { _ in
        }, editMessageFactCheck: { _ in
        }, sendGift: { _ in
        }, openUniqueGift: { _ in
        }, openMessageFeeException: {
        }, requestMessageUpdate: { _, _, _ in
        }, cancelInteractiveKeyboardGestures: {
        }, dismissTextInput: {
        }, scrollToMessageId: { _, _ in
        }, scrollToMessageIdWithAnchor: { _, _ in
        }, navigateToStory: { _, _ in
        }, attemptedNavigationToPrivateQuote: { _ in
        }, forceUpdateWarpContents: {
        }, playShakeAnimation: {
        }, displayQuickShare: { _, _ ,_ in
        }, updateChatLocationThread: { _, _ in
        }, requestToggleTodoMessageItem: { _, _, _ in
        }, displayTodoToggleUnavailable: { _ in
        }, openStarsPurchase: { _ in
        }, openRankInfo: { _, _, _ in
        }, openSetPeerAvatar: {
        }, displayPollRestrictedToast: { _ in
        }, automaticMediaDownloadSettings: MediaAutoDownloadSettings.defaultSettings, pollActionState: ChatInterfacePollActionState(), stickerSettings: ChatInterfaceStickerSettings(), presentationContext: ChatPresentationContext(context: context, backgroundNode: nil))
        
        self.dimNode = ASDisplayNode()
        self.dimNode.backgroundColor = UIColor(white: 0.0, alpha: 0.5)
        
        self.containerContainingNode = ASDisplayNode()
        self.containerContainingNode.clipsToBounds = true
        
        self.contentNode = ASDisplayNode()
        
        self.controlsNode = OverlayAudioPlayerControlsNode(account: context.account, engine: context.engine, accountManager: context.sharedContext.accountManager, presentationData: self.presentationData, status: context.sharedContext.mediaManager.musicMediaPlayerState, chatLocation: self.chatLocation, source: self.source)
        self.controlsNode.getParentController = getParentController
        
        self.historyBackgroundNode = ASDisplayNode()
        self.historyBackgroundNode.isLayerBacked = true
        
        self.historyBackgroundContentNode = ASDisplayNode()
        self.historyBackgroundContentNode.isLayerBacked = true
        self.historyBackgroundContentNode.backgroundColor = self.presentationData.theme.list.itemModalBlocksBackgroundColor
        
        self.historyBackgroundNode.addSubnode(self.historyBackgroundContentNode)
        
        self.historyFrameNode = SparseNode()
        self.historyFrameLeftOverlayNode = ASDisplayNode()
        self.historyFrameLeftOverlayNode.backgroundColor = self.presentationData.theme.list.modalBlocksBackgroundColor
        
        self.historyFrameRightOverlayNode = ASDisplayNode()
        self.historyFrameRightOverlayNode.backgroundColor = self.presentationData.theme.list.modalBlocksBackgroundColor
        
        self.historyFrameTopOverlayClipNode = ASDisplayNode()
        self.historyFrameTopOverlayClipNode.clipsToBounds = true
        
        self.historyFrameTopOverlayNode = ASDisplayNode()
        self.historyFrameTopOverlayNode.cornerRadius = 38.0
        self.historyFrameTopOverlayNode.clipsToBounds = true
        self.historyFrameTopOverlayNode.backgroundColor = self.presentationData.theme.list.modalBlocksBackgroundColor
        self.historyFrameTopOverlayNode.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        
        self.historyFrameTopMaskNode = ASImageNode()
        self.historyFrameTopMaskNode.displaysAsynchronously = false
        self.historyFrameTopMaskNode.image = generateCornersImage(theme: self.presentationData.theme)
        self.historyFrameTopMaskNode.isUserInteractionEnabled = false
        
        let tagMask: EngineMessage.Tags
        switch type {
            case .music:
                tagMask = .music
            case .voice:
                tagMask = .voiceOrInstantVideo
            case .file:
                tagMask = .file
        }
                
        let chatLocationContextHolder = Atomic<ChatLocationContextHolder?>(value: nil)
        self.historyNode = ChatHistoryListNodeImpl(
            context: context,
            updatedPresentationData: (context.sharedContext.currentPresentationData.with({ $0 }), context.sharedContext.presentationData),
            systemStyle: .glass,
            chatLocation: chatLocation,
            chatLocationContextHolder: chatLocationContextHolder,
            adMessagesContext: nil,
            tag: .tag(tagMask),
            source: self.source,
            subject: .message(id: .id(initialMessageId), highlight: ChatControllerSubject.MessageHighlight(quote: nil), timecode: nil, setupReply: false),
            controllerInteraction: self.controllerInteraction,
            selectedMessages: .single(nil),
            mode: .list(reversed: self.currentIsReversed, reverseGroups: !self.currentIsReversed, displayHeaders: .none, hintLinks: false, isGlobalSearch: self.isGlobalSearch, isMusicPlaylist: true),
            isChatPreview: false,
            messageTransitionNode: { return nil
            }
        )
        self.historyNode.clipsToBounds = true
        
        self.collapseNode = HighlightableButtonNode()
        self.collapseNode.displaysAsynchronously = false
        self.collapseNode.setImage(generateCollapseIcon(theme: self.presentationData.theme), for: [])
        
        // The handle has no tap of its own (the sheet is dragged down); VoiceOver gets it as a button that closes the player.
        self.collapseAccessibilityNode = AccessibilityAreaNode()
        self.collapseAccessibilityNode.accessibilityLabel = self.presentationData.strings.VoiceOver_Common_Collapse
        self.collapseAccessibilityNode.accessibilityTraits = [.button]
        
        self.albumArtBackground = UIVisualEffectView()
        self.albumArtBackground.contentView.addSubview(self.albumArtNode.view)
        self.albumArtNode.isUserInteractionEnabled = false
        
        super.init()
        
        self.backgroundColor = nil
        self.isOpaque = false
        
        self.historyNode.preloadPages = true
        self.historyNode.stackFromBottom = true
        self.historyNode.areContentAnimationsEnabled = true
        self.historyNode.contentPositionChanged = { [weak self] offset in
            self?.updateHistoryContentOffset(offset, transition: .immediate)
        }
        self.historyNode.updateFloatingHeaderOffset = { [weak self] offset, transition in
            if let strongSelf = self {
                strongSelf.updateFloatingHeaderOffset(offset: offset, transition: transition)
            }
        }
        
        self.historyNode.endedInteractiveDragging = { [weak self] _ in
            guard let self else {
                return
            }
            switch self.historyNode.visibleContentOffset() {
            case let .known(value):
                if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case let .savedMusic(_, _, canReorder) = playlistLocation, canReorder {
                    
                } else {
                    if value <= -10.0 {
                        self.requestDismiss()
                    }
                }
            default:
                break
            }
        }
        
        self.controlsNode.updateIsExpanded = { [weak self] in
            if let strongSelf = self, let validLayout = strongSelf.validLayout {
                strongSelf.containerLayoutUpdated(validLayout, transition: .animated(duration: 0.5, curve: .spring))
            }
        }
        
        self.controlsNode.requestAlbumArtDisplay = { [weak self] fileReferenceAndAlbumArt in
            guard let self, let layout = self.validLayout else {
                return
            }
            self.currentAlbumArt = fileReferenceAndAlbumArt
            
            if let (fileReference, albumArt) = fileReferenceAndAlbumArt {
                self.albumArtNode.setSignal(playerAlbumArt(engine: self.context.engine, fileReference: fileReference, albumArt: albumArt, thumbnail: false))
            }
            
            self.containerLayoutUpdated(layout, transition: .animated(duration: 0.25, curve: .easeInOut))
        }
        
        self.controlsNode.requestCollapse = { [weak self] in
            self?.requestDismiss()
        }
        
        self.controlsNode.requestShare = { [weak self] subject in
            self?.requestShare(subject)
        }
        
        self.controlsNode.requestSearchByArtist = { [weak self] artist in
            self?.requestSearchByArtist(artist)
        }
        
        self.controlsNode.requestLayout = { [weak self] transition in
            if let self, let validLayout = self.validLayout {
                self.containerLayoutUpdated(validLayout, transition: transition)
            }
        }
        
        self.controlsNode.updateOrder = { [weak self] order in
            if let strongSelf = self {
                let reversed: Bool
                if case .regular = order {
                    reversed = false
                } else {
                    reversed = true
                }
                if reversed != strongSelf.currentIsReversed {
                    strongSelf.currentIsReversed = reversed
                    if let itemId = strongSelf.controlsNode.currentItemId as? PeerMessagesMediaPlaylistItemId {
                        strongSelf.transitionToUpdatedHistoryNode(atMessage: itemId.messageId)
                    }
                }
            }
        }
        
        self.controlsNode.control = { [weak self] action in
            if let strongSelf = self {
                strongSelf.context.sharedContext.mediaManager.playlistControl(action, type: strongSelf.type)
            }
        }
        
        self.controlsNode.requestSaveToProfile = { [weak self] file in
            if let self {
                self.addToSavedMusic(file: file)
            }
        }
        
        self.controlsNode.requestRemoveFromProfile = { [weak self] file in
            if let self {
                self.removeFromSavedMusic(file: file)
            }
        }
        
        self.addSubnode(self.dimNode)
        self.addSubnode(self.containerContainingNode)
        self.containerContainingNode.addSubnode(self.contentNode)
        self.contentNode.addSubnode(self.historyBackgroundNode)
        self.contentNode.addSubnode(self.historyNode)
        self.contentNode.addSubnode(self.historyFrameNode)
        self.contentNode.addSubnode(self.controlsNode)
        if self.kyoFullScreenMusic {
            self.contentNode.backgroundColor = self.presentationData.theme.list.modalBlocksBackgroundColor
            self.kyoMusicCloseButton.setImage(UIImage(systemName: "xmark.circle.fill")?.withTintColor(self.presentationData.theme.list.itemPrimaryTextColor), for: [])
            self.kyoMusicCloseButton.isAccessibilityElement = true
            self.kyoMusicCloseButton.accessibilityTraits = .button
            self.kyoMusicCloseButton.accessibilityLabel = self.presentationData.strings.Common_Close
            self.kyoMusicCloseButton.addTarget(self, action: #selector(self.kyoCloseMusic), forControlEvents: .touchUpInside)
            self.contentNode.addSubnode(self.kyoMusicCloseButton)
        }
        if self.kyoAppleMusicUI {
            let playerView = KyoAppleMusicPlayerView()
            playerView.onDismiss = { [weak self] in
                self?.requestDismiss()
            }
            playerView.onDismissProgress = { [weak self] progress in
                guard let self else { return }
                self.dimNode.alpha = max(0.0, 1.0 - progress * 0.85)
            }
            playerView.onTogglePlayPause = { [weak self] in
                guard let self else { return }
                self.context.sharedContext.mediaManager.playlistControl(.playback(.togglePlayPause), type: self.type)
            }
            playerView.onPrevious = { [weak self] in
                guard let self else { return }
                self.context.sharedContext.mediaManager.playlistControl(.previous, type: self.type)
            }
            playerView.onNext = { [weak self] in
                guard let self else { return }
                self.context.sharedContext.mediaManager.playlistControl(.next, type: self.type)
            }
            playerView.onSeek = { [weak self] time in
                guard let self else { return }
                self.context.sharedContext.mediaManager.playlistControl(.seek(time), type: self.type)
            }
            playerView.onToggleQueue = { [weak self] in
                self?.setKyoAppleMusicQueueVisible(true, animated: true)
            }
            playerView.onToggleSaved = { [weak self] in
                guard let self, let file = self.controlsNode.currentFileReference, let isSaved = self.isSaved else { return }
                if isSaved {
                    self.removeFromSavedMusic(file: file)
                } else {
                    self.addToSavedMusic(file: file)
                }
            }
            playerView.onMoreTapped = { [weak self] sourceView in
                self?.presentKyoAppleMusicMoreMenu(sourceView: sourceView)
            }
            playerView.onArtistTapped = { [weak self] performer in
                self?.requestSearchByArtist(performer)
            }
            playerView.onRetryLyrics = { [weak self] in
                self?.fetchKyoAppleMusicLyrics(forceReload: true)
            }
            self.kyoAppleMusicView = playerView
            self.contentNode.view.addSubview(playerView)

            self.kyoAppleMusicBackButton.cornerRadius = 18.0
            self.kyoAppleMusicBackButton.clipsToBounds = true
            self.kyoAppleMusicBackButton.addTarget(self, action: #selector(self.kyoShowAppleMusicPlayer), forControlEvents: .touchUpInside)
            self.contentNode.addSubnode(self.kyoAppleMusicBackButton)

            self.kyoAppleMusicShuffleButton.cornerRadius = 18.0
            self.kyoAppleMusicShuffleButton.clipsToBounds = true
            self.kyoAppleMusicShuffleButton.addTarget(self, action: #selector(self.kyoToggleShuffle), forControlEvents: .touchUpInside)
            self.contentNode.addSubnode(self.kyoAppleMusicShuffleButton)

            self.kyoAppleMusicRepeatButton.cornerRadius = 18.0
            self.kyoAppleMusicRepeatButton.clipsToBounds = true
            self.kyoAppleMusicRepeatButton.addTarget(self, action: #selector(self.kyoCycleRepeat), forControlEvents: .touchUpInside)
            self.contentNode.addSubnode(self.kyoAppleMusicRepeatButton)

            self.updateKyoAppleMusicQueueBarAppearance()
            self.setKyoAppleMusicQueueVisible(false, animated: false)

            self.kyoAppleMusicSettingsObserver = NotificationCenter.default.addObserver(
                forName: KyoMediaSettings.musicPreferencesDidChange,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.refreshKyoAppleMusicPreferences()
            }
        }
        
        self.historyFrameNode.addSubnode(self.historyFrameLeftOverlayNode)
        self.historyFrameNode.addSubnode(self.historyFrameRightOverlayNode)
        self.historyFrameNode.addSubnode(self.historyFrameTopOverlayClipNode)
        self.historyFrameTopOverlayClipNode.addSubnode(self.historyFrameTopOverlayNode)
        self.historyFrameNode.addSubnode(self.historyFrameTopMaskNode)
        self.historyFrameNode.addSubnode(self.collapseNode)
        self.historyFrameNode.addSubnode(self.collapseAccessibilityNode)
        self.collapseAccessibilityNode.activate = { [weak self] in
            guard let self else {
                return false
            }
            self.requestDismiss()
            return true
        }
        
        self.historyNode.beganInteractiveDragging = { [weak self] _ in
            self?.controlsNode.collapse()
        }
        
        openMessageImpl = { [weak self] id in
            if let strongSelf = self, let instantPageLocation = strongSelf.playlistLocation as? InstantPagePlaylistLocation, instantPageLocation.messageId != nil, id.namespace == Namespaces.Message.Local {
                // Re-seed the SAME playlist at the tapped track. Letting openChatMessage build a
                // PeerMessagesMediaPlaylist over these rows would be wrong twice: they are
                // synthesized Local messages whose MessageReference cannot revalidate a stale file
                // reference, and replacing the playlist would desync the bubble's own play/pause.
                strongSelf.playInstantPageTrack(atMediaIndex: Int(id.id), location: instantPageLocation)
                return false
            }
            if let strongSelf = self, strongSelf.isNodeLoaded, let message = strongSelf.historyNode.messageInCurrentHistoryView(id)?._asMessage() {
                var playlistLocation: PeerMessagesPlaylistLocation?
                if let location = strongSelf.playlistLocation as? PeerMessagesPlaylistLocation {
                    if case let .custom(messages, canReorder, _, loadMore, hidePanel) = location {
                        playlistLocation = .custom(messages: messages, canReorder: canReorder, at: id, loadMore: loadMore, hidePanel: hidePanel)
                    } else if case let .savedMusic(context, _, canReorder) = location {
                        playlistLocation = .savedMusic(context: context, at: id.id, canReorder: canReorder)
                    }
                }
                return strongSelf.context.sharedContext.openChatMessage(OpenChatMessageParams(context: strongSelf.context, chatLocation: nil, chatFilterTag: nil, chatLocationContextHolder: nil, message: message, standalone: false, reverseMessageGalleryOrder: false, navigationController: nil, dismissInput: { }, present: { _, _, _ in }, transitionNode: { _, _, _ in return nil }, addToTransitionSurface: { _ in }, openUrl: { _ in }, openPeer: { _, _ in }, callPeer: { _, _ in }, openConferenceCall: { _ in
                }, enqueueMessage: { _ in }, sendSticker: nil, sendEmoji: nil, setupTemporaryHiddenMedia: { _, _, _ in }, chatAvatarHiddenMedia: { _, _ in }, playlistLocation: playlistLocation))
            }
            return false
        }
        
        openMessageContextMenuImpl = { [weak self] message, node, rect, gesture in
            guard let self else {
                return
            }
            self.openMessageContextMenu(message: message, node: node, frame: rect, gesture: gesture as? ContextGesture)
        }
        
        self.presentationDataDisposable = context.sharedContext.presentationData.startStrict(next: { [weak self] presentationData in
            if let strongSelf = self {
                if strongSelf.presentationData.theme !== presentationData.theme || strongSelf.presentationData.strings !== presentationData.strings {
                    strongSelf.updatePresentationData(presentationData)
                }
            }
        })
        
        let copyProtectionEnabled: Signal<Bool, NoError>
        if case let .peer(peerId) = self.chatLocation {
            if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case .savedMusic = playlistLocation {
                copyProtectionEnabled = .single(false)
            } else if peerId.namespace == Namespaces.Peer.CloudUser {
                copyProtectionEnabled = context.engine.data.subscribe(
                    TelegramEngine.EngineData.Item.Peer.CopyProtectionEnabled(id: peerId),
                    TelegramEngine.EngineData.Item.Peer.MyCopyProtectionEnabled(id: peerId)
                ) |> map { copyProtectionEnabled, myCopyProtectionEnabled in
                    return copyProtectionEnabled || myCopyProtectionEnabled
                }
            } else {
                copyProtectionEnabled = context.engine.data.subscribe(TelegramEngine.EngineData.Item.Peer.CopyProtectionEnabled(id: peerId))
            }
        } else {
            copyProtectionEnabled = .single(false)
        }
        
        let peer: Signal<EnginePeer?, NoError>
        if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case let .savedMusic(savedMusicContext, _, _) = playlistLocation {
            peer = context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: savedMusicContext.peerId))
        } else {
            peer = .single(nil)
        }
        
        self.dataDisposable = combineLatest(
            queue: Queue.mainQueue(),
            context.engine.peers.savedMusicIds(),
            copyProtectionEnabled,
            peer
        ).start(next: { [weak self] savedIds, copyProtectionEnabled, peer in
            guard let self else {
                return
            }
            let isFirstTime = self.savedIds == nil
            self.savedIds = savedIds
            self.savedIdsPromise.set(.single(savedIds))
            self.copyProtectionEnabled = copyProtectionEnabled
            self.controlsNode.forceCopyProtected.set(copyProtectionEnabled)
            self.peer = peer
            
            let transition: ContainedViewLayoutTransition = isFirstTime ? .immediate : .animated(duration: 0.5, curve: .spring)
            if let validLayout = self.validLayout {
                self.containerLayoutUpdated(validLayout, transition: transition)
            }
        })
        
        self.ready.set(
            combineLatest(
                self.historyNode.historyState.get()
                |> take(1),
                self.savedIdsPromise.get()
                |> filter {
                    $0 != nil
                }
                |> take(1)
            )
            |> map { _, _ -> Bool in
                return true
            }
        )
        
        self.setupReordering()
        
        self.albumArtBackground.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.albumArtTapped(_:))))

        if self.kyoAppleMusicUI {
            self.kyoAppleMusicDisposable.set((context.sharedContext.mediaManager.musicMediaPlayerState
            |> deliverOnMainQueue).startStrict(next: { [weak self] value in
                self?.updateKyoAppleMusicState(value)
            }))
        }
    }
    
    deinit {
        self.presentationDataDisposable?.dispose()
        self.replacementHistoryNodeReadyDisposable.dispose()
        self.dataDisposable?.dispose()
        self.saveMediaDisposable?.dispose()
        self.kyoAppleMusicDisposable.dispose()
        self.kyoAppleMusicArtworkDisposable.dispose()
        if let observer = self.kyoAppleMusicSettingsObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if self.kyoAppleMusicUI {
            KyoLyricsService.shared.cancelCurrentFetch()
            KyoMusicArtworkLoader.shared.cancelActiveLookup()
        }
    }
    
    override func didLoad() {
        super.didLoad()
        
        self.dimNode.view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.dimTapGesture(_:))))
        
        let panRecognizer = DirectionalPanGestureRecognizer(target: self, action: #selector(self.panGesture(_:)))
        panRecognizer.delegate = self.wrappedGestureRecognizerDelegate
        panRecognizer.delaysTouchesBegan = false
        panRecognizer.cancelsTouchesInView = true
        panRecognizer.shouldBegin = { [weak self] point in
            guard let self else {
                return false
            }
            if self.kyoAppleMusicUI && !self.kyoAppleMusicShowingQueue {
                return false
            }
            if self.historyFrameTopOverlayNode.bounds.contains(self.view.convert(point, to: self.historyFrameTopOverlayNode.view)) {
                return true
            }
            if self.controlsNode.bounds.contains(self.view.convert(point, to: self.controlsNode.view)) {
                return true
            }
            return false
        }
        self.view.addGestureRecognizer(panRecognizer)
    }
    
    /// Rebuilds the rich message's playlist re-anchored on `mediaIndex`, exactly as tapping the
    /// track inside the bubble does. `InstantPageMedia`'s url/caption/credit are not read by
    /// `InstantPageMediaPlaylistItem` — playbackData and displayData both derive entirely from the
    /// file's own attributes — so reconstructing them as nil is lossless here.
    private func playInstantPageTrack(atMediaIndex mediaIndex: Int, location: InstantPagePlaylistLocation) {
        guard let webPage = location.webPage, let messageId = location.messageId else {
            return
        }
        var items: [InstantPageMedia] = []
        var initialItemIndex = 0
        for track in location.tracks {
            if track.index == mediaIndex {
                initialItemIndex = items.count
            }
            items.append(InstantPageMedia(index: track.index, media: .file(track.file), url: nil, caption: nil, credit: nil))
        }
        guard !items.isEmpty else {
            return
        }
        var isVoice = false
        if case let .file(file) = items[initialItemIndex].media {
            isVoice = file.isVoice
        }
        // The playlist id must stay `.richMessage(messageId:)`: the bubble's own play/pause and
        // scrubber are bound to it via filteredPlaylistState(playlistId:itemId:).
        let playlist = InstantPageMediaPlaylist(
            playlistId: .richMessage(messageId: messageId),
            webPage: webPage,
            messageReference: location.messageReference,
            items: items,
            initialItemIndex: initialItemIndex
        )
        self.context.sharedContext.mediaManager.setPlaylist(
            (self.context, playlist),
            type: isVoice ? .voice : .music,
            control: .playback(.play)
        )
    }

    private func setupReordering() {
        guard let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case let .savedMusic(savedMusicContext, _, canReorder) = playlistLocation, canReorder else {
            return
        }
        let _ = (self.context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: savedMusicContext.peerId))
        |> deliverOnMainQueue).start(next: { [weak self] peer in
            guard let self, let peer = peer.flatMap({ PeerReference($0) }) else {
                return
            }

            self.historyNode.reorderItem = { fromIndex, toIndex, transactionOpaqueState -> Signal<Bool, NoError> in
                guard let filteredEntries = (transactionOpaqueState as? ChatHistoryTransactionOpaqueState)?.historyView.filteredEntries, !filteredEntries.isEmpty else {
                    return .single(false)
                }
                
                func mapIndex(_ uiIndex: Int) -> Int {
                    return filteredEntries.count - 1 - uiIndex
                }

                let mappedFromIndex = mapIndex(fromIndex)
                guard filteredEntries.indices.contains(mappedFromIndex), case let .MessageEntry(fromMessage, _, _, _, _, _) = filteredEntries[mappedFromIndex], let fromFile = fromMessage.media.first(where: { $0 is TelegramMediaFile }) as? TelegramMediaFile else {
                    return .single(false)
                }

                var afterFile: TelegramMediaFile?
                if toIndex > 0 {
                    let afterMappedIndex = mapIndex(toIndex - 1)
                    if filteredEntries.indices.contains(afterMappedIndex), case let .MessageEntry(afterMessage, _, _, _, _, _) = filteredEntries[afterMappedIndex], let file = afterMessage.media.first(where: { $0 is TelegramMediaFile }) as? TelegramMediaFile {
                        afterFile = file
                    }
                } else {
                    afterFile = nil
                }
                
                let _ = savedMusicContext.addMusic(
                    file: .savedMusic(peer: peer, media: fromFile),
                    afterFile: afterFile.flatMap { .savedMusic(peer: peer, media: $0) }
                ).start()

                return .single(true)
            }
        })
        self.historyNode.autoScrollWhenReordering = false
        self.historyNode.didEndScrollingWithOverscroll = { [weak self] in
            guard let self else {
                return
            }
            self.requestDismiss()
        }
    }

    
    func updatePresentationData(_ presentationData: PresentationData) {
        self.presentationData = presentationData
        
        self.historyBackgroundContentNode.backgroundColor = self.hasAnyHistoryMessages == true ? self.presentationData.theme.list.itemModalBlocksBackgroundColor : self.presentationData.theme.list.modalPlainBackgroundColor
        self.historyFrameLeftOverlayNode.backgroundColor = self.hasAnyHistoryMessages == true ? self.presentationData.theme.list.modalBlocksBackgroundColor : self.presentationData.theme.list.modalPlainBackgroundColor
        self.historyFrameRightOverlayNode.backgroundColor = self.hasAnyHistoryMessages == true ? self.presentationData.theme.list.modalBlocksBackgroundColor : self.presentationData.theme.list.modalPlainBackgroundColor
        self.historyFrameTopOverlayNode.backgroundColor = self.hasAnyHistoryMessages == true ? self.presentationData.theme.list.modalBlocksBackgroundColor : self.presentationData.theme.list.modalPlainBackgroundColor
        self.historyFrameTopMaskNode.image = generateCornersImage(theme: self.presentationData.theme)
        
        self.collapseNode.setImage(generateCollapseIcon(theme: self.presentationData.theme), for: [])
        self.collapseAccessibilityNode.accessibilityLabel = self.presentationData.strings.VoiceOver_Common_Collapse
        
        self.controlsNode.updatePresentationData(self.presentationData)
        if self.kyoFullScreenMusic {
            self.contentNode.backgroundColor = self.presentationData.theme.list.modalBlocksBackgroundColor
            self.kyoMusicCloseButton.setImage(UIImage(systemName: "xmark.circle.fill")?.withTintColor(self.presentationData.theme.list.itemPrimaryTextColor), for: [])
            self.kyoMusicCloseButton.accessibilityLabel = self.presentationData.strings.Common_Close
        }
        if self.kyoAppleMusicUI {
            self.updateKyoAppleMusicQueueBarAppearance()
            if var state = self.kyoAppleMusicLastState {
                state.strings = self.kyoAppleMusicStrings()
                self.kyoAppleMusicLastState = state
                self.kyoAppleMusicView?.updateState(state, animated: false)
            }
        }
    }

    @objc private func kyoCloseMusic() {
        self.requestDismiss()
    }

    @objc private func kyoShowAppleMusicPlayer() {
        self.setKyoAppleMusicQueueVisible(false, animated: true)
    }

    @objc private func kyoToggleShuffle() {
        let nextOrder: MusicPlaybackSettingsOrder = self.kyoAppleMusicOrder == .random ? .regular : .random
        let _ = updateMusicPlaybackSettingsInteractively(accountManager: self.context.sharedContext.accountManager, {
            return $0.withUpdatedOrder(nextOrder)
        }).startStandalone()
        self.context.sharedContext.mediaManager.playlistControl(.setOrder(nextOrder), type: self.type)
    }

    @objc private func kyoCycleRepeat() {
        let nextLooping: MusicPlaybackSettingsLooping
        switch self.kyoAppleMusicLooping {
        case .none:
            nextLooping = .all
        case .all:
            nextLooping = .item
        case .item:
            nextLooping = .none
        }
        let _ = updateMusicPlaybackSettingsInteractively(accountManager: self.context.sharedContext.accountManager, {
            return $0.withUpdatedLooping(nextLooping)
        }).startStandalone()
        self.context.sharedContext.mediaManager.playlistControl(.setLooping(nextLooping), type: self.type)
    }

    private func kyoAppleMusicStrings() -> KyoAppleMusicPlayerStrings {
        let s = self.presentationData.strings
        let lyricsStrings = KyoLyricsViewStrings(
            searching: s.kyoText("Media.LyricsSearching", "Searching for lyrics…", "Поиск текста…"),
            notFound: s.kyoText("Media.LyricsNotFound", "Lyrics not available", "Текст не найден"),
            instrumental: s.kyoText("Media.LyricsInstrumental", "Instrumental", "Инструментальный трек"),
            retry: s.kyoText("Media.LyricsRetry", "Retry", "Повторить"),
            providerCreditFormat: s.kyoText("Media.LyricsProviderCredit", "Lyrics · {0}", "Текст · {0}")
        )
        return KyoAppleMusicPlayerStrings(
            unknownTrack: s.MediaPlayer_UnknownTrack,
            unknownArtist: s.MediaPlayer_UnknownArtist,
            queue: s.kyoText("Media.Queue", "Queue", "Очередь"),
            nowPlaying: s.kyoText("Media.NowPlaying", "Now Playing", "Сейчас играет"),
            lyrics: s.kyoText("Media.Lyrics", "Lyrics", "Текст"),
            shuffle: s.kyoText("Media.Shuffle", "Shuffle", "Перемешать"),
            repeatMode: s.kyoText("Media.Repeat", "Repeat", "Повтор"),
            repeatOne: s.kyoText("Media.RepeatOne", "Repeat One", "Повторять трек"),
            airPlay: s.kyoText("Media.AirPlay", "AirPlay", "AirPlay"),
            moreOptions: s.kyoText("Media.MoreOptions", "More Options", "Ещё"),
            addToProfile: s.kyoText("Media.AddToProfile", "Add to Profile", "Добавить в профиль"),
            removeFromProfile: s.kyoText("Media.RemoveFromProfile", "Remove from Profile", "Убрать из профиля"),
            previousTrack: s.kyoText("Media.PreviousTrack", "Previous Track", "Предыдущий трек"),
            nextTrack: s.kyoText("Media.NextTrack", "Next Track", "Следующий трек"),
            play: s.kyoText("Media.Play", "Play", "Воспроизвести"),
            pause: s.kyoText("Media.Pause", "Pause", "Пауза"),
            playbackPosition: s.kyoText("Media.PlaybackPosition", "Playback Position", "Позиция воспроизведения"),
            lyricsStrings: lyricsStrings
        )
    }

    private func updateKyoAppleMusicQueueBarAppearance() {
        let theme = self.presentationData.theme
        let s = self.presentationData.strings

        self.kyoAppleMusicBackButton.backgroundColor = theme.list.itemCheckColors.fillColor
        let backConfig = UIImage.SymbolConfiguration(pointSize: 13.0, weight: .semibold)
        let backImage = UIImage(systemName: "waveform", withConfiguration: backConfig)?.withTintColor(theme.list.itemCheckColors.foregroundColor, renderingMode: .alwaysOriginal)
        let nowPlayingTitle = s.kyoText("Media.NowPlaying", "Now Playing", "Сейчас играет")
        self.kyoAppleMusicBackButton.setTitle(nowPlayingTitle, with: Font.semibold(13.0), with: theme.list.itemCheckColors.foregroundColor, for: [])
        self.kyoAppleMusicBackButton.setImage(backImage, for: [])
        self.kyoAppleMusicBackButton.contentEdgeInsets = UIEdgeInsets(top: 0.0, left: 12.0, bottom: 0.0, right: 14.0)
        self.kyoAppleMusicBackButton.contentSpacing = 6.0
        self.kyoAppleMusicBackButton.accessibilityLabel = nowPlayingTitle

        let pillConfig = UIImage.SymbolConfiguration(pointSize: 14.5, weight: .semibold)
        let isShuffleActive = self.kyoAppleMusicOrder == .random
        self.kyoAppleMusicShuffleButton.backgroundColor = isShuffleActive
            ? theme.list.itemCheckColors.fillColor
            : theme.list.itemBlocksBackgroundColor.withAlphaComponent(0.92)
        let shuffleColor = isShuffleActive ? theme.list.itemCheckColors.foregroundColor : theme.list.itemPrimaryTextColor
        self.kyoAppleMusicShuffleButton.setImage(UIImage(systemName: "shuffle", withConfiguration: pillConfig)?.withTintColor(shuffleColor, renderingMode: .alwaysOriginal), for: [])
        self.kyoAppleMusicShuffleButton.accessibilityLabel = s.kyoText("Media.Shuffle", "Shuffle", "Перемешать")

        let isRepeatActive = self.kyoAppleMusicLooping != .none
        self.kyoAppleMusicRepeatButton.backgroundColor = isRepeatActive
            ? theme.list.itemCheckColors.fillColor
            : theme.list.itemBlocksBackgroundColor.withAlphaComponent(0.92)
        let repeatColor = isRepeatActive ? theme.list.itemCheckColors.foregroundColor : theme.list.itemPrimaryTextColor
        let repeatSymbol = self.kyoAppleMusicLooping == .item ? "repeat.1" : "repeat"
        self.kyoAppleMusicRepeatButton.setImage(UIImage(systemName: repeatSymbol, withConfiguration: pillConfig)?.withTintColor(repeatColor, renderingMode: .alwaysOriginal), for: [])
        self.kyoAppleMusicRepeatButton.accessibilityLabel = self.kyoAppleMusicLooping == .item
            ? s.kyoText("Media.RepeatOne", "Repeat One", "Повторять трек")
            : s.kyoText("Media.Repeat", "Repeat", "Повтор")
    }

    private func setKyoAppleMusicQueueVisible(_ visible: Bool, animated: Bool) {
        self.kyoAppleMusicShowingQueue = visible
        guard let playerView = self.kyoAppleMusicView else { return }
        if let parent = self.getParentController() {
            parent.statusBar.statusBarStyle = visible ? .Ignore : .White
        }
        let transition: ContainedViewLayoutTransition = (animated && !UIAccessibility.isReduceMotionEnabled)
            ? .animated(duration: 0.28, curve: .easeInOut)
            : .immediate
        self.updateContainerContainingNodeTransform(transition: transition)

        let apply = {
            self.dimNode.backgroundColor = visible ? UIColor(white: 0.0, alpha: 0.5) : UIColor.black
            self.dimNode.alpha = 1.0
            playerView.alpha = visible ? 0.0 : 1.0
            playerView.isUserInteractionEnabled = !visible
            let queueAlpha: CGFloat = visible ? 1.0 : 0.0
            self.historyBackgroundNode.alpha = queueAlpha
            self.historyNode.alpha = queueAlpha
            self.historyFrameNode.alpha = queueAlpha
            self.controlsNode.alpha = queueAlpha
            self.kyoAppleMusicBackButton.alpha = queueAlpha
            self.kyoAppleMusicShuffleButton.alpha = queueAlpha
            self.kyoAppleMusicRepeatButton.alpha = queueAlpha
            self.historyNode.isUserInteractionEnabled = visible
            self.historyFrameNode.isUserInteractionEnabled = visible
            self.controlsNode.isUserInteractionEnabled = visible
            self.kyoAppleMusicBackButton.isUserInteractionEnabled = visible
            self.kyoAppleMusicShuffleButton.isUserInteractionEnabled = visible
            self.kyoAppleMusicRepeatButton.isUserInteractionEnabled = visible
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.28, delay: 0.0, options: [.beginFromCurrentState, .curveEaseInOut], animations: apply)
        } else {
            apply()
        }
    }

    private func refreshKyoAppleMusicPreferences() {
        let mediaSettings = KyoMediaSettings()
        if var state = self.kyoAppleMusicLastState {
            let lyricsTurnedOn = !state.lyricsEnabled && mediaSettings.appleMusicLyricsEnabled
            state.lyricsEnabled = mediaSettings.appleMusicLyricsEnabled
            state.emulateWords = mediaSettings.appleMusicLyricsWordEmulation
            self.kyoAppleMusicLastState = state
            self.kyoAppleMusicView?.updateState(state, animated: true)
            if lyricsTurnedOn && !self.kyoAppleMusicTrackKey.isEmpty {
                self.fetchKyoAppleMusicLyrics(forceReload: false)
            }
        }
        if mediaSettings.appleMusicAutoArtwork && !self.kyoAppleMusicHasTelegramArt && !self.kyoAppleMusicTrackKey.isEmpty {
            self.lookupOnlineArtworkIfNeeded(
                trackKey: self.kyoAppleMusicTrackKey,
                title: self.kyoAppleMusicCurrentTitle,
                performer: self.kyoAppleMusicCurrentPerformer
            )
        }
    }

    private func lookupOnlineArtworkIfNeeded(trackKey: String, title: String?, performer: String?) {
        guard KyoMediaSettings().appleMusicAutoArtwork, !self.kyoAppleMusicHasTelegramArt else { return }
        KyoMusicArtworkLoader.shared.lookupArtwork(trackKey: trackKey, title: title, artist: performer) { [weak self] image, palette in
            guard let self, self.kyoAppleMusicTrackKey == trackKey, !self.kyoAppleMusicHasTelegramArt else { return }
            if let image {
                self.kyoAppleMusicView?.setArtwork(image, palette: palette, animated: true)
            }
        }
    }

    private func fetchKyoAppleMusicLyrics(forceReload: Bool) {
        guard KyoMediaSettings().appleMusicLyricsEnabled else { return }
        let trackKey = self.kyoAppleMusicTrackKey
        guard !trackKey.isEmpty else { return }
        let title = (self.kyoAppleMusicCurrentTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let artist = (self.kyoAppleMusicCurrentPerformer ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            self.kyoAppleMusicView?.updateLyrics(trackKey: trackKey, status: .notFound, result: nil)
            return
        }
        self.kyoAppleMusicView?.updateLyrics(trackKey: trackKey, status: .loading, result: nil)
        let query = KyoLyricsQuery(
            trackKey: trackKey,
            title: title,
            artist: artist,
            album: nil,
            durationSeconds: Int(self.kyoAppleMusicCurrentDuration.rounded())
        )
        KyoLyricsService.shared.fetch(query: query, forceReload: forceReload) { [weak self] status, result in
            guard let self, self.kyoAppleMusicTrackKey == trackKey else { return }
            self.kyoAppleMusicView?.updateLyrics(trackKey: trackKey, status: status, result: result)
        }
    }

    private func updateKyoAppleMusicState(_ value: (Account, SharedMediaPlayerItemPlaybackStateOrLoading, MediaManagerPlayerType)?) {
        guard let playerView = self.kyoAppleMusicView else { return }
        var title: String?
        var performer: String?
        var isPlaying = false
        var isBuffering = false
        var timestamp = 0.0
        var generationTimestamp = 0.0
        var duration = 0.0
        var baseRate = 1.0
        var artworkValue: (Account, SharedMediaPlaybackAlbumArt)?
        var stableItemId = ""

        if let (account, stateOrLoading, _) = value, case let .state(state) = stateOrLoading {
            let orderOrLoopChanged = self.kyoAppleMusicOrder != state.order || self.kyoAppleMusicLooping != state.looping
            self.kyoAppleMusicOrder = state.order
            self.kyoAppleMusicLooping = state.looping
            self.kyoAppleMusicRate = AudioPlaybackRate(state.status.baseRate)
            timestamp = state.status.timestamp
            generationTimestamp = state.status.generationTimestamp
            duration = state.status.duration
            baseRate = state.status.baseRate
            stableItemId = String(describing: state.item.stableId)
            switch state.status.status {
            case .playing:
                isPlaying = true
            case let .buffering(_, whilePlaying, _, _):
                isPlaying = whilePlaying
                isBuffering = true
            case .paused:
                isPlaying = false
            }
            if let displayData = state.item.displayData {
                switch displayData {
                case let .music(trackTitle, trackPerformer, albumArt, _, _):
                    title = trackTitle
                    performer = trackPerformer
                    if let albumArt {
                        artworkValue = (account, albumArt)
                    }
                case let .voice(author, _):
                    title = author?.displayTitle(strings: self.presentationData.strings, displayOrder: self.presentationData.nameDisplayOrder)
                    performer = self.presentationData.strings.kyoText("Media.VoiceMessage", "Voice Message", "Голосовое сообщение")
                case let .instantVideo(author, _, _):
                    title = author?.displayTitle(strings: self.presentationData.strings, displayOrder: self.presentationData.nameDisplayOrder)
                }
            }
            if orderOrLoopChanged {
                self.updateKyoAppleMusicQueueBarAppearance()
            }
        }
        self.kyoAppleMusicPerformer = performer
        self.kyoAppleMusicSavedState = self.isSaved

        let mediaSettings = KyoMediaSettings()
        let newTrackKey = "\(stableItemId)|\(title ?? "")|\(performer ?? "")"
        let trackChanged = newTrackKey != self.kyoAppleMusicTrackKey
        if trackChanged {
            self.kyoAppleMusicTrackKey = newTrackKey
            self.kyoAppleMusicCurrentTitle = title
            self.kyoAppleMusicCurrentPerformer = performer
            self.kyoAppleMusicCurrentDuration = duration
            self.kyoAppleMusicHasTelegramArt = false
            self.kyoAppleMusicLastArtwork = nil
            self.kyoAppleMusicArtworkDisposable.set(nil)
            KyoMusicArtworkLoader.shared.cancelActiveLookup()
            KyoLyricsService.shared.cancelCurrentFetch()
            playerView.setArtwork(nil, palette: .defaultAmbient, animated: true)
        } else if duration > 0.0 && self.kyoAppleMusicCurrentDuration <= 0.0 {
            self.kyoAppleMusicCurrentDuration = duration
        }

        let playerState = KyoAppleMusicPlayerState(
            trackKey: newTrackKey,
            title: title,
            performer: performer,
            isPlaying: isPlaying,
            isBuffering: isBuffering,
            timestamp: timestamp,
            generationTimestamp: generationTimestamp,
            duration: duration,
            baseRate: baseRate,
            order: self.kyoAppleMusicOrder,
            looping: self.kyoAppleMusicLooping,
            savedMusic: self.kyoAppleMusicSavedState,
            copyProtected: self.copyProtectionEnabled,
            lyricsEnabled: mediaSettings.appleMusicLyricsEnabled,
            emulateWords: mediaSettings.appleMusicLyricsWordEmulation,
            strings: self.kyoAppleMusicStrings()
        )
        self.kyoAppleMusicLastState = playerState
        playerView.updateState(playerState, animated: true)

        if let (account, albumArt) = artworkValue {
            if self.kyoAppleMusicLastArtwork != albumArt {
                self.kyoAppleMusicLastArtwork = albumArt
                let capturedKey = newTrackKey
                let capturedTitle = title
                let capturedPerformer = performer
                self.kyoAppleMusicArtworkDisposable.set((playerAlbumArt(
                    engine: TelegramEngine(account: account),
                    fileReference: albumArt.fullSizeResource.file,
                    albumArt: albumArt,
                    thumbnail: false,
                    drawPlaceholderWhenEmpty: false
                )
                |> map { generator -> UIImage? in
                    let arguments = TransformImageArguments(corners: ImageCorners(), imageSize: CGSize(width: 640.0, height: 640.0), boundingSize: CGSize(width: 640.0, height: 640.0), intrinsicInsets: .zero)
                    return generator(arguments)?.generateImage()
                }
                |> deliverOnMainQueue).startStrict(next: { [weak self] image in
                    guard let self, self.kyoAppleMusicTrackKey == capturedKey else { return }
                    if let image {
                        self.kyoAppleMusicHasTelegramArt = true
                        KyoMusicArtworkLoader.shared.cancelActiveLookup()
                        KyoMusicArtworkLoader.shared.extractPalette(for: image, cacheKey: capturedKey) { [weak self] palette in
                            guard let self, self.kyoAppleMusicTrackKey == capturedKey else { return }
                            self.kyoAppleMusicView?.setArtwork(image, palette: palette, animated: true)
                        }
                    } else if !self.kyoAppleMusicHasTelegramArt {
                        self.lookupOnlineArtworkIfNeeded(trackKey: capturedKey, title: capturedTitle, performer: capturedPerformer)
                    }
                }))
            }
        } else if trackChanged {
            self.lookupOnlineArtworkIfNeeded(trackKey: newTrackKey, title: title, performer: performer)
        }

        if trackChanged && mediaSettings.appleMusicLyricsEnabled {
            self.fetchKyoAppleMusicLyrics(forceReload: false)
        }
    }

    private func presentKyoAppleMusicMoreMenu(sourceView: UIView) {
        let s = self.presentationData.strings
        var items: [ContextMenuItem] = []
        if let file = self.controlsNode.currentFileReference, let isSaved = self.isSaved {
            let title = isSaved
                ? s.kyoText("Media.RemoveFromProfile", "Remove from Profile", "Убрать из профиля")
                : s.MediaPlayer_ContextMenu_SaveTo_Profile
            let symbol = isSaved ? "minus.circle" : "plus.circle"
            items.append(.action(ContextMenuActionItem(text: title, icon: { theme in
                return UIImage(systemName: symbol)?.withTintColor(theme.contextMenu.primaryColor, renderingMode: .alwaysOriginal)
            }, action: { [weak self] _, dismiss in
                dismiss(.default)
                guard let self else { return }
                if isSaved {
                    self.removeFromSavedMusic(file: file)
                } else {
                    self.addToSavedMusic(file: file)
                }
            })))
        }
        if !self.copyProtectionEnabled, let file = self.controlsNode.currentFileReference {
            items.append(.action(ContextMenuActionItem(text: s.kyoText("Media.ShareTrack", "Share", "Поделиться"), icon: { theme in
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Forward"), color: theme.contextMenu.primaryColor)
            }, action: { [weak self] _, dismiss in
                dismiss(.default)
                self?.requestShare(.media(file.abstract, nil))
            })))
        }
        if !items.isEmpty {
            items.append(.separator)
        }
        items.append(.action(ContextMenuActionItem(text: s.kyoText("Media.Shuffle", "Shuffle", "Перемешать"), icon: { [weak self] theme in
            if self?.kyoAppleMusicOrder == .random {
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
            }
            return UIImage(systemName: "shuffle")?.withTintColor(theme.contextMenu.primaryColor, renderingMode: .alwaysOriginal)
        }, action: { [weak self] _, dismiss in
            dismiss(.default)
            self?.kyoToggleShuffle()
        })))
        let repeatTitle: String
        let repeatSymbol: String
        switch self.kyoAppleMusicLooping {
        case .none:
            repeatTitle = s.kyoText("Media.Repeat", "Repeat", "Повтор")
            repeatSymbol = "repeat"
        case .all:
            repeatTitle = s.kyoText("Media.RepeatAll", "Repeat All", "Повторять всё")
            repeatSymbol = "repeat"
        case .item:
            repeatTitle = s.kyoText("Media.RepeatOne", "Repeat One", "Повторять трек")
            repeatSymbol = "repeat.1"
        }
        items.append(.action(ContextMenuActionItem(text: repeatTitle, icon: { [weak self] theme in
            if self?.kyoAppleMusicLooping != .none {
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
            }
            return UIImage(systemName: repeatSymbol)?.withTintColor(theme.contextMenu.primaryColor, renderingMode: .alwaysOriginal)
        }, action: { [weak self] _, dismiss in
            dismiss(.default)
            self?.kyoCycleRepeat()
        })))
        items.append(.action(ContextMenuActionItem(text: s.kyoText("Media.PlaybackSpeed", "Playback Speed", "Скорость воспроизведения"), icon: { theme in
            return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Speed"), color: theme.contextMenu.primaryColor)
        }, action: { [weak self] controller, _ in
            guard let self else { return }
            let rates: [(String, AudioPlaybackRate)] = [("0.5×", .x0_5), ("1×", .x1), ("1.25×", .custom(1250)), ("1.5×", .x1_5), ("2×", .x2)]
            var subItems: [ContextMenuItem] = [
                .action(ContextMenuActionItem(text: s.Common_Back, icon: { theme in
                    return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Back"), color: theme.contextMenu.primaryColor)
                }, iconPosition: .left, action: { c, _ in
                    c?.popItems()
                })),
                .separator
            ]
            for (label, rate) in rates {
                let isCurrent = abs(self.kyoAppleMusicRate.doubleValue - rate.doubleValue) < 0.01
                subItems.append(.action(ContextMenuActionItem(text: label, icon: { theme in
                    guard isCurrent else { return nil }
                    return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
                }, action: { [weak self] _, dismiss in
                    dismiss(.default)
                    self?.context.sharedContext.mediaManager.playlistControl(.setBaseRate(rate), type: self?.type)
                })))
            }
            controller?.pushItems(items: .single(ContextController.Items(content: .list(subItems))))
        })))
        if let performer = self.kyoAppleMusicPerformer, !performer.isEmpty {
            items.append(.action(ContextMenuActionItem(text: s.kyoText("Media.SearchByArtist", "Search by Artist", "Искать по исполнителю"), icon: { theme in
                return UIImage(systemName: "magnifyingglass")?.withTintColor(theme.contextMenu.primaryColor, renderingMode: .alwaysOriginal)
            }, action: { [weak self] _, dismiss in
                dismiss(.default)
                self?.requestSearchByArtist(performer)
            })))
        }
        let nextOrder: MusicPlaybackSettingsOrder = self.kyoAppleMusicOrder == .reversed ? .regular : .reversed
        items.append(.action(ContextMenuActionItem(text: s.kyoText("Media.ReverseOrder", "Reverse Order", "Обратный порядок"), icon: { theme in
            if self.kyoAppleMusicOrder == .reversed {
                return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Check"), color: theme.contextMenu.primaryColor)
            }
            return UIImage(systemName: "arrow.up.arrow.down")?.withTintColor(theme.contextMenu.primaryColor, renderingMode: .alwaysOriginal)
        }, action: { [weak self] _, dismiss in
            dismiss(.default)
            guard let self else { return }
            let _ = updateMusicPlaybackSettingsInteractively(accountManager: self.context.sharedContext.accountManager, {
                return $0.withUpdatedOrder(nextOrder)
            }).startStandalone()
            self.context.sharedContext.mediaManager.playlistControl(.setOrder(nextOrder), type: self.type)
        })))
        let controller = makeContextController(presentationData: self.presentationData, source: .reference(KyoAppleMusicMoreReferenceSource(sourceView: sourceView)), items: .single(ContextController.Items(content: .list(items))), gesture: nil)
        self.getParentController()?.presentInGlobalOverlay(controller)
    }

    private func dismissAllTooltips() {
        guard let controller = self.getParentController() else {
            return
        }
        controller.window?.forEachController({ controller in
            if let controller = controller as? UndoOverlayController {
                controller.dismissWithCommitAction()
            }
        })
        controller.forEachController({ controller in
            if let controller = controller as? UndoOverlayController {
                controller.dismissWithCommitAction()
            }
            return true
        })
    }
    
    func forwardToSavedMessages(file: FileMediaReference) {
        self.dismissAllTooltips()
        
        let _ = self.context.engine.messages.enqueueOutgoingMessage(to: self.context.account.peerId, replyTo: nil, content: .file(file)).start()
        
        let controller = UndoOverlayController(
            presentationData: self.presentationData,
            content: .forward(savedMessages: true, text: self.presentationData.strings.MediaPlayer_AudioForwardedToSavedMesagesTooltip),
            action: { _ in
                return true
            }
        )
        self.getParentController()?.present(controller, in: .current)
    }
    
    private func updateMusicSaved(file: FileMediaReference, isSaved: Bool) {
        if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case let .savedMusic(savedMusicContext, _, _) = playlistLocation, savedMusicContext.peerId == self.context.account.peerId {
            if isSaved {
                let _ = savedMusicContext.addMusic(file: file).start()
            } else {
                let _ = savedMusicContext.removeMusic(file: file).start()
            }
        } else {
            if isSaved {
                let _ = self.context.engine.peers.addSavedMusic(file: file).start()
            } else {
                let _ = self.context.engine.peers.removeSavedMusic(file: file).start()
            }
        }
    }
    
    func addToSavedMusic(file: FileMediaReference) {
        self.dismissAllTooltips()
        
        var actionText: String? = self.presentationData.strings.MediaPlayer_SavedMusic_AddedToProfile_View
        if let itemId = self.controlsNode.currentItemId as? PeerMessagesMediaPlaylistItemId, itemId.messageId.namespace == Namespaces.Message.Local && itemId.messageId.peerId == self.context.account.peerId {
            actionText = nil
        }
        
        let controller = UndoOverlayController(
            presentationData: self.presentationData,
            content: .universalImage(
                image: generateTintedImage(image: UIImage(bundleImageName: "Peer Info/SavedMusic"), color: .white)!,
                size: nil,
                title: nil,
                text: self.presentationData.strings.MediaPlayer_SavedMusic_AddedToProfile,
                customUndoText: actionText,
                timeout: 3.0
            ),
            action: { [weak self] action in
                if let self, case .undo = action {
                    let _ = (self.context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: self.context.account.peerId))
                    |> deliverOnMainQueue).start(next: { [weak self] peer in
                        guard let self, let peer else {
                            return
                        }
                        let context = self.context
                        Task { @MainActor [weak self] in
                            context.sharedContext.pushPeerInfoController(context: context, peer: peer, mode: .myProfile, source: self?.getParentController(), push: { [weak self] controller in
                                guard let self, let navigationController = (self.getParentController() as? OverlayAudioPlayerControllerImpl)?.parentNavigationController else {
                                    return
                                }
                                self.requestDismiss()
                                navigationController.pushViewController(controller)
                            })
                        }
                    })
                }
                return true
            }
        )
        self.getParentController()?.present(controller, in: .current)
        
        self.updateMusicSaved(file: file, isSaved: true)
    }
    
    func removeFromSavedMusic(file: FileMediaReference) {
        self.dismissAllTooltips()
                        
        let controller = UndoOverlayController(
            presentationData: self.presentationData,
            content: .universalImage(
                image: generateTintedImage(image: UIImage(bundleImageName: "Peer Info/SavedMusic"), color: .white)!,
                size: nil,
                title: nil,
                text: self.presentationData.strings.MediaPlayer_SavedMusic_RemovedFromProfile,
                customUndoText: nil,
                timeout: 3.0
            ),
            action: { _ in
                return true
            }
        )
        
        if let itemId = self.controlsNode.currentItemId as? PeerMessagesMediaPlaylistItemId, itemId.messageId.namespace == Namespaces.Message.Local && itemId.messageId.peerId == self.context.account.peerId, self.historyNode.originalHistoryView?.entries.count == 1 {
            if let navigationController = (self.getParentController() as? OverlayAudioPlayerControllerImpl)?.parentNavigationController {
                self.requestDismiss()
                navigationController.presentOverlay(controller: controller)
                
                self.context.sharedContext.mediaManager.setPlaylist(nil, type: self.type, control: .playback(.pause))
            }
        } else {
            self.getParentController()?.present(controller, in: .current)
        }
        
        self.updateMusicSaved(file: file, isSaved: false)
    }
    
    private var isSaved: Bool? {
        if self .copyProtectionEnabled {
            return nil
        }
        if case let .peer(peerId) = self.chatLocation, peerId.namespace == Namespaces.Peer.SecretChat {
            return nil
        }
        guard let fileReference = self.controlsNode.currentFileReference else {
            return nil
        }
        return self.savedIds?.contains(fileReference.media.fileId.id)
    }
    
    private func updateHistoryContentOffset(_ offset: ListViewVisibleContentOffset, transition: ContainedViewLayoutTransition) {
        switch offset {
        case let .known(value):
            self.historyContentOffset = value
        case .none:
            self.historyContentOffset = 0.0
        case .unknown:
            break
        }
        
        self.updateContainerContainingNodeTransform(transition: transition)
    }
    
    private func updateContainerContainingNodeTransform(transition: ContainedViewLayoutTransition) {
        guard let layout = self.validLayout else {
            return
        }
        
        if self.kyoFullScreenMusic || (self.kyoAppleMusicUI && !self.kyoAppleMusicShowingQueue) || layout.metrics.widthClass == .regular {
            transition.updateTransform(layer: self.containerContainingNode.layer, transform: CATransform3DIdentity)
            if self.containerUsesCornerRadii {
                self.containerUsesCornerRadii = false
                self.containerContainingNode.layer.setCornerRadii(CornerRadii(uniform: 0.0))
            }
            transition.updateCornerRadius(node: self.containerContainingNode, cornerRadius: 0.0)
            return
        }
        
        let expandDistance = self.effectiveHeaderHeight
        let topOffsetFraction = max(0.0, min(1.0, self.historyContentOffset / expandDistance))
        
        let minScale: CGFloat = (layout.size.width - 6.0 * 2.0) / layout.size.width
        let minScaledTranslation: CGFloat = (layout.size.height - layout.size.height * minScale) * 0.5 - 6.0
        
        let scale = minScale * (1.0 - topOffsetFraction) + topOffsetFraction
        let scaledTranslation = minScaledTranslation * (1.0 - topOffsetFraction)
        
        var containerTransform = CATransform3DIdentity
        containerTransform = CATransform3DTranslate(containerTransform, 0.0, scaledTranslation, 0.0)
        containerTransform = CATransform3DScale(containerTransform, scale, scale, scale)
        
        transition.updateTransform(layer: self.containerContainingNode.layer, transform: containerTransform)
        
        let containerCornerRadius = max(22.0, layout.deviceMetrics.screenCornerRadius)
        let screenCornerRadii = layout.screenCornerRadii
        if !screenCornerRadii.isUniform, CALayer.cornerRadiiSupported {
            // iPhone Duo's cover screen: the container fills the screen, so each corner follows its own screen corner
            // (8pt on the hinge side, 59pt outside) rather than one radius.
            self.containerUsesCornerRadii = true
            self.containerContainingNode.layer.setCornerRadii(screenCornerRadii)
        } else {
            if self.containerUsesCornerRadii {
                self.containerUsesCornerRadii = false
                self.containerContainingNode.layer.setCornerRadii(CornerRadii(uniform: containerCornerRadius))
            }
            transition.updateCornerRadius(node: self.containerContainingNode, cornerRadius: containerCornerRadius)
        }
    }
    
    private var effectiveHeaderHeight: CGFloat {
        var headerHeight: CGFloat = self.kyoFullScreenMusic ? 48.0 : 38.0
        if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case .savedMusic = playlistLocation {
            headerHeight = 78.0
        }
        return headerHeight
    }
    
    /// A replacement must have its final geometry before it reports its first floating offset.
    private func playlistLayout(_ layout: ContainerViewLayout, controlsHeight: CGFloat) -> (frame: CGRect, insets: UIEdgeInsets) {
        let canReorder: Bool
        if let location = self.playlistLocation as? PeerMessagesPlaylistLocation, case let .savedMusic(_, _, value) = location {
            canReorder = value
        } else {
            canReorder = false
        }
        let headerBottom = max(layout.statusBarHeight ?? 0.0, layout.safeInsets.top) + self.effectiveHeaderHeight
        let list = KyoMusicPlayerLayout.playlistLayout(size: layout.size, headerBottom: headerBottom, controlsHeight: controlsHeight, fullScreen: self.kyoFullScreenMusic, canReorder: canReorder)
        let margins = layout.listSideMargins(base: 16.0)
        return (list.frame, UIEdgeInsets(top: list.topInset, left: margins.left, bottom: 0.0, right: margins.right))
    }

    func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        self.validLayout = layout
                
        transition.updateFrame(node: self.dimNode, frame: CGRect(origin: CGPoint(), size: layout.size))
        transition.updateFrameAsPositionAndBounds(node: self.containerContainingNode, frame: CGRect(origin: CGPoint(), size: layout.size))
        transition.updateFrame(node: self.contentNode, frame: CGRect(origin: CGPoint(), size: layout.size))
        
        // The bottom controls panel spans iPhone Duo's side strip; it keeps clear only of a corner block at the bottom.
        // Equal insets keep the controls across the full width, as before.
        let controlsBottomInsets = layout.bottomEdgeSideInsets()
        let controlsLeftInset: CGFloat = layout.safeInsets.left != layout.safeInsets.right ? controlsBottomInsets.left : 0.0
        let controlsRightInset: CGFloat = layout.safeInsets.left != layout.safeInsets.right ? controlsBottomInsets.right : 0.0
        let controlsHeight = self.controlsNode.updateLayout(width: layout.size.width, leftInset: controlsLeftInset, rightInset: controlsRightInset, bottomInset: layout.intrinsicInsets.bottom, maxHeight: layout.size.height, savedMusic: self.isSaved, transition: transition)

        let controlsFrame = CGRect(origin: CGPoint(x: 0.0, y: layout.size.height - controlsHeight), size: CGSize(width: layout.size.width, height: controlsHeight))
        let controlsTransition = self.controlsNode.frame.width > 0.0 ? transition : .immediate
        controlsTransition.updateFrame(node: self.controlsNode, frame: controlsFrame)

        let layoutTopInset: CGFloat = max(layout.statusBarHeight ?? 0.0, layout.safeInsets.top)
        // The playlist keeps 16pt clear of a side strip (iPhone Duo), so its rows and header stay out of the strip and of
        // the status corner above it when the sheet rises to the top; 16pt on each side otherwise.
        let listSideMargins = layout.listSideMargins(base: 16.0)
        let headerHeight = self.effectiveHeaderHeight
        let list = self.playlistLayout(layout, controlsHeight: controlsHeight)
        if self.kyoFullScreenMusic {
            transition.updateFrame(node: self.kyoMusicCloseButton, frame: CGRect(x: max(layout.safeInsets.left, 16.0), y: layoutTopInset, width: 44.0, height: 44.0))
        }
        if let playerView = self.kyoAppleMusicView {
            playerView.frame = CGRect(origin: .zero, size: layout.size)
            playerView.updateSafeInsets(UIEdgeInsets(top: layoutTopInset, left: layout.safeInsets.left, bottom: layout.intrinsicInsets.bottom, right: layout.safeInsets.right))
            let isSavedMusicLocation: Bool
            if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case .savedMusic = playlistLocation {
                isSavedMusicLocation = true
            } else {
                isSavedMusicLocation = false
            }
            let barY = layoutTopInset + (isSavedMusicLocation ? 56.0 : 10.0)
            let rightMargin = max(layout.safeInsets.right, 16.0)
            let backSize = self.kyoAppleMusicBackButton.measure(CGSize(width: 220.0, height: 36.0))
            let pillWidth = max(116.0, backSize.width)
            let backX = layout.size.width - rightMargin - pillWidth
            transition.updateFrame(node: self.kyoAppleMusicBackButton, frame: CGRect(x: backX, y: barY, width: pillWidth, height: 36.0))
            let repeatX = backX - 8.0 - 36.0
            let shuffleX = repeatX - 8.0 - 36.0
            transition.updateFrame(node: self.kyoAppleMusicRepeatButton, frame: CGRect(x: repeatX, y: barY, width: 36.0, height: 36.0))
            transition.updateFrame(node: self.kyoAppleMusicShuffleButton, frame: CGRect(x: shuffleX, y: barY, width: 36.0, height: 36.0))
            if self.kyoAppleMusicSavedState != self.isSaved, var state = self.kyoAppleMusicLastState {
                self.kyoAppleMusicSavedState = self.isSaved
                state.savedMusic = self.isSaved
                self.kyoAppleMusicLastState = state
                playerView.updateState(state, animated: false)
            }
        }
        
        transition.updateFrame(node: self.historyNode, frame: list.frame)

        let (duration, curve) = listViewAnimationDurationAndCurve(transition: transition)
        let updateSizeAndInsets = ListViewUpdateSizeAndInsets(size: list.frame.size, insets: list.insets, itemOffsetInsets: list.insets, duration: duration, curve: curve)
        self.historyNode.updateLayout(transition: transition, updateSizeAndInsets: updateSizeAndInsets)
        if let replacementHistoryNode = self.replacementHistoryNode {
            transition.updateFrame(node: replacementHistoryNode, frame: list.frame)
            let updateSizeAndInsets = ListViewUpdateSizeAndInsets(size: list.frame.size, insets: list.insets, itemOffsetInsets: list.insets, duration: 0.0, curve: .Default(duration: nil))
            replacementHistoryNode.updateLayout(transition: transition, updateSizeAndInsets: updateSizeAndInsets)
        }

        if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case .savedMusic = playlistLocation {
            self.kyoMusicCloseButton.isHidden = true
            let leftControlItems: [GlassControlGroupComponent.Item] = [
                GlassControlGroupComponent.Item(
                    id: AnyHashable("close"),
                    content: .icon("Navigation/Close"),
                    action: { [weak self] in
                        guard let self else {
                            return
                        }
                        self.requestDismiss()
                    }
                )
            ]
            var rightControlItems: [GlassControlGroupComponent.Item] = []
            if let playlistLocation = self.playlistLocation as? PeerMessagesPlaylistLocation, case let .savedMusic(savedMusicContext, _, _) = playlistLocation, savedMusicContext.peerId == self.context.account.peerId {
                rightControlItems.append(
                    GlassControlGroupComponent.Item(
                        id: AnyHashable("add"),
                        content: .icon("Navigation/Add"),
                        action: { [weak self] in
                            guard let self else {
                                return
                            }
                            self.requestAdd()
                        },
                        accessibilityLabel: self.presentationData.strings.VoiceOver_Common_Add
                    )
                )
            }
            
            let headerInset: CGFloat = 16.0
            let headerButtonsSize = self.headerButtons.update(
                transition: ComponentTransition(transition),
                component: AnyComponent(
                    GlassControlPanelComponent(
                        theme: self.presentationData.theme,
                        leftItem: GlassControlPanelComponent.Item(
                            items: leftControlItems,
                            background: .panel
                        ),
                        centralItem: nil,
                        rightItem: rightControlItems.isEmpty ? nil : GlassControlPanelComponent.Item(
                            items: rightControlItems,
                            background: .panel
                        ),
                        centerAlignmentIfPossible: true,
                        isDark: self.presentationData.theme.overallDarkAppearance
                    )
                ),
                environment: {},
                containerSize: CGSize(width: layout.size.width - listSideMargins.left - listSideMargins.right, height: 44.0)
            )
            if let headerButtonsView = self.headerButtons.view {
                if headerButtonsView.superview == nil {
                    self.historyFrameNode.view.addSubview(headerButtonsView)
                }
                headerButtonsView.frame = CGRect(origin: CGPoint(x: listSideMargins.left, y: headerInset), size: headerButtonsSize)
            }
            
            let titleString: String
            if let peer = self.peer {
                if peer.id == self.context.account.peerId {
                    titleString = self.presentationData.strings.MediaPlayer_PlaylistYourTitle
                } else {
                    titleString = self.presentationData.strings.MediaPlayer_PlaylistTitle(peer.compactDisplayTitle).string
                }
            } else {
                titleString = ""
            }
            
            // Centred between the header's buttons, in the band the header keeps to.
            let titleAvailableWidth = layout.size.width - listSideMargins.left - listSideMargins.right - 54.0 * 2.0
            let titleSize = self.title.update(
                transition: ComponentTransition(transition),
                component: AnyComponent(
                    MultilineTextComponent(text: .plain(NSAttributedString(string: titleString, font: Font.semibold(17.0), textColor: self.presentationData.theme.list.itemPrimaryTextColor)))
                ),
                environment: {},
                containerSize: CGSize(width: titleAvailableWidth, height: headerHeight)
            )
            if let titleView = self.title.view {
                if titleView.superview == nil {
                    self.historyFrameNode.view.addSubview(titleView)
                }
                titleView.frame = CGRect(origin: CGPoint(x: listSideMargins.left + 54.0 + floor((titleAvailableWidth - titleSize.width) / 2.0), y: 29.0), size: titleSize)
            }
        }
        
        transition.updateFrame(node: self.collapseNode, frame: CGRect(origin: CGPoint(x: 0.0, y: -7.0), size: CGSize(width: layout.size.width, height: 30.0)))
        transition.updateFrame(node: self.collapseAccessibilityNode, frame: CGRect(origin: CGPoint(x: 0.0, y: -7.0), size: CGSize(width: layout.size.width, height: 30.0)))
        
        self.updateHistoryContentOffset(self.historyNode.visibleContentOffset(), transition: transition)
        
        self.albumArtBackground.frame = CGRect(origin: .zero, size: layout.size)
        
        if let _ = self.currentAlbumArt {
            var animateIn = false
            if self.albumArtBackground.superview == nil {
                self.view.addSubview(self.albumArtBackground)
                animateIn = true
            }
            // iPhone Duo: beside a side strip the cover keeps to the band between the side insets (in folded portrait it
            // reached 31pt into the strip and the status corner). Elsewhere the insets are equal and the band is the
            // whole width, as before.
            let albumArtBandInsets: (left: CGFloat, right: CGFloat) = layout.safeInsets.left != layout.safeInsets.right ? (layout.safeInsets.left, layout.safeInsets.right) : (0.0, 0.0)
            let albumArtBandWidth = layout.size.width - albumArtBandInsets.left - albumArtBandInsets.right
            let albumArtSide = min(360.0, albumArtBandWidth - 32.0)
            let albumArtSize = CGSize(width: albumArtSide, height: albumArtSide)
            self.albumArtNode.frame = CGRect(origin: CGPoint(x: albumArtBandInsets.left + floorToScreenPixels((albumArtBandWidth - albumArtSize.width) / 2.0), y: floorToScreenPixels((layout.size.height - albumArtSize.height) / 2.0)), size: albumArtSize)
            
            let makeLargeAlbumArtLayout = self.albumArtNode.asyncLayout()
            let applyLargeAlbumArt = makeLargeAlbumArtLayout(TransformImageArguments(corners: ImageCorners(radius: 4.0), imageSize: albumArtSize, boundingSize: albumArtSize, intrinsicInsets: UIEdgeInsets()))
            applyLargeAlbumArt()
            
            if animateIn {
                self.controlsNode.albumArtNode.alpha = 0.0
                
                let sourceFrame = self.controlsNode.albumArtNode.view.convert(self.controlsNode.albumArtNode.bounds, to: self.albumArtBackground.contentView)
                ContainedViewLayoutTransition.animated(duration: 0.4, curve: .spring).animateFrame(node: self.albumArtNode, from: sourceFrame)
                UIView.animate(withDuration: 0.2, animations: {
                    self.albumArtBackground.effect = UIBlurEffect(style: self.presentationData.theme.overallDarkAppearance ? .dark : .light)
                })
            }
        } else {
            self.controlsNode.albumArtNode.alpha = 1.0
            
            if self.albumArtBackground.superview != nil {
                let fadeTransition = ComponentTransition(transition)
                fadeTransition.setBlur(layer: self.albumArtNode.layer, radius: 10.0)
                fadeTransition.setAlpha(layer: self.albumArtNode.layer, alpha: 0.0)
                
                UIView.animate(withDuration: 0.2, animations: {
                    self.albumArtBackground.effect = nil
                }, completion: { _ in
                    self.albumArtBackground.removeFromSuperview()
                    ComponentTransition.immediate.setBlur(layer: self.albumArtNode.layer, radius: 0.0)
                    ComponentTransition.immediate.setAlpha(layer: self.albumArtNode.layer, alpha: 1.0)
                })
            }
        }
        
        var layout = layout
        layout.intrinsicInsets.bottom = controlsHeight + (self.historyNode.hasAnyMessages ? 0.0 : 8.0)
        self.getParentController()?.presentationContext.containerLayoutUpdated(layout, transition: transition)
    }
    
    func animateIn() {
        self.layer.animateBoundsOriginYAdditive(from: -self.bounds.size.height, to: 0.0, duration: 0.3, timingFunction: kCAMediaTimingFunctionSpring)
        self.dimNode.layer.animateAlpha(from: 0.0, to: 1.0, duration: 0.2)
        self.dimNode.layer.animatePosition(from: CGPoint(x: 0.0, y: -self.bounds.size.height), to: CGPoint(), duration: 0.3, timingFunction: kCAMediaTimingFunctionSpring, removeOnCompletion: true, additive: true)
    }
    
    func animateOut(completion: (() -> Void)?) {
        self.dismissAllTooltips()
        
        self.layer.animateBoundsOriginYAdditive(from: self.bounds.origin.y, to: -self.bounds.size.height, duration: 0.3, timingFunction: kCAMediaTimingFunctionSpring, removeOnCompletion: false, completion: { _ in
            completion?()
        })
        self.dimNode.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, removeOnCompletion: false)
        self.dimNode.layer.animatePosition(from: CGPoint(), to: CGPoint(x: 0.0, y: -self.bounds.size.height), duration: 0.3, timingFunction: kCAMediaTimingFunctionSpring, removeOnCompletion: false, additive: true)
    }
    
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let result = super.hitTest(point, with: event)
        if !self.bounds.contains(point) {
            return nil
        }
        if !self.kyoFullScreenMusic && !(self.kyoAppleMusicUI && !self.kyoAppleMusicShowingQueue) && self.albumArtBackground.superview == nil && point.y < self.historyFrameNode.frame.minY {
            return self.dimNode.view
        }
        return result
    }
    
    @objc func dimTapGesture(_ recognizer: UITapGestureRecognizer) {
        if case .ended = recognizer.state {
            self.requestDismiss()
        }
    }
    
    @objc func albumArtTapped(_ recognizer: UITapGestureRecognizer) {
        if case .ended = recognizer.state, let layout = self.validLayout {
            self.currentAlbumArt = nil
            self.containerLayoutUpdated(layout, transition: .animated(duration: 0.3, curve: .easeInOut))
        }
    }
            
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if let recognizer = gestureRecognizer as? UIPanGestureRecognizer {
            let location = recognizer.location(in: self.view)
            if let view = super.hitTest(location, with: nil) {
                if let gestureRecognizers = view.gestureRecognizers, view != self.view {
                    for gestureRecognizer in gestureRecognizers {
                        if let panGestureRecognizer = gestureRecognizer as? UIPanGestureRecognizer, gestureRecognizer.isEnabled {
                            if panGestureRecognizer.state != .began {
                                panGestureRecognizer.isEnabled = false
                                panGestureRecognizer.isEnabled = true
                            }
                        }
                    }
                }
            }
        }
        return true
    }
    
    @objc func panGesture(_ recognizer: UIPanGestureRecognizer) {
        switch recognizer.state {
            case .began:
                self.dismissAllTooltips()
            case .changed:
                let translation = recognizer.translation(in: self.contentNode.view)
                var bounds = self.contentNode.bounds
                bounds.origin.y = -translation.y
                bounds.origin.y = min(0.0, bounds.origin.y)
                if bounds.origin.y < 0.0 {
                    //let delta = -bounds.origin.y
                    //bounds.origin.y = -((1.0 - (1.0 / (((delta) * 0.55 / (50.0)) + 1.0))) * 50.0)
                }
                
                self.contentNode.bounds = bounds
            case .ended:
                let translation = recognizer.translation(in: self.contentNode.view)
                var bounds = self.contentNode.bounds
                bounds.origin.y = -translation.y
                if bounds.origin.y < 0.0 {
                    //let delta = -bounds.origin.y
                    //bounds.origin.y = -((1.0 - (1.0 / (((delta) * 0.55 / (50.0)) + 1.0))) * 50.0)
                }
                
                let velocity = recognizer.velocity(in: self.contentNode.view)
                
                if (bounds.minY < -60.0 || velocity.y > 300.0) {
                    self.requestDismiss()
                } else {
                    let previousBounds = self.bounds
                    var bounds = self.bounds
                    bounds.origin.y = 0.0
                    self.contentNode.bounds = bounds
                    self.contentNode.layer.animateBounds(from: previousBounds, to: self.contentNode.bounds, duration: 0.3, timingFunction: CAMediaTimingFunctionName.easeInEaseOut.rawValue)
                }
            case .cancelled:
                let previousBounds = self.contentNode.bounds
                var bounds = self.contentNode.bounds
                bounds.origin.y = 0.0
                self.contentNode.bounds = bounds
                self.contentNode.layer.animateBounds(from: previousBounds, to: self.contentNode.bounds, duration: 0.3, timingFunction: CAMediaTimingFunctionName.easeInEaseOut.rawValue)
            default:
                break
        }
    }
    
    private func updateFloatingHeaderOffset(offset: CGFloat, transition: ContainedViewLayoutTransition) {
        guard let layout = self.validLayout else {
            return
        }
        self.floatingHeaderOffset = offset
        let previousHasAnyHistoryMessages = self.hasAnyHistoryMessages
        self.hasAnyHistoryMessages = self.historyNode.hasAnyMessages
        self.controlsNode.hasPlainBackground = !self.historyNode.hasAnyMessages
        
        // The playlist's side margins (wider beside iPhone Duo's side strip), which the list insets match.
        let listSideMargins = layout.listSideMargins(base: 16.0)
        let headerHeight: CGFloat = self.effectiveHeaderHeight

        let layoutTopInset: CGFloat = max(layout.statusBarHeight ?? 0.0, layout.safeInsets.top)

        let rawControlsOffset = offset + layoutTopInset
        var backgroundOffset = max(layoutTopInset, rawControlsOffset)
        if !self.historyNode.hasAnyMessages {
            backgroundOffset += 25.0
        }
        
        let backgroundFrame = CGRect(origin: CGPoint(x: 0.0, y: backgroundOffset + headerHeight), size: CGSize(width: layout.size.width, height: layout.size.height))
        
        let frameFrame = CGRect(origin: CGPoint(x: 0.0, y: backgroundOffset), size: CGSize(width: layout.size.width, height: layout.size.height))
        let topOverlayFrame = CGRect(origin: CGPoint(x: 0.0, y: 0.0), size: CGSize(width: layout.size.width, height: headerHeight))
        let leftOverlayFrame = CGRect(origin: CGPoint(x: 0.0, y: topOverlayFrame.maxY - 1.0), size: CGSize(width: listSideMargins.left, height: layout.size.height))
        let rightOverlayFrame = CGRect(origin: CGPoint(x: layout.size.width - listSideMargins.right, y: topOverlayFrame.maxY - 1.0), size: CGSize(width: listSideMargins.right, height: layout.size.height))
        
        transition.updateFrame(node: self.historyFrameNode, frame: frameFrame)
        self.historyFrameTopOverlayClipNode.frame = topOverlayFrame
        self.historyFrameTopOverlayNode.frame = CGRect(origin: .zero, size: CGSize(width: topOverlayFrame.width, height: 78.0))
        self.historyFrameLeftOverlayNode.frame = leftOverlayFrame
        self.historyFrameRightOverlayNode.frame = rightOverlayFrame
        if let image = self.historyFrameTopMaskNode.image {
            self.historyFrameTopMaskNode.frame = CGRect(origin: CGPoint(x: listSideMargins.left, y: topOverlayFrame.maxY - 1.0), size: CGSize(width: layout.size.width - listSideMargins.left - listSideMargins.right, height: image.size.height))
        }
        self.historyFrameTopMaskNode.isHidden = self.controlsNode.hasPlainBackground
        
        let previousBackgroundFrame = self.historyBackgroundNode.frame
        if !backgroundFrame.equalTo(previousBackgroundFrame) {
            self.historyBackgroundNode.frame = backgroundFrame
            self.historyBackgroundContentNode.frame = CGRect(origin: CGPoint(), size: backgroundFrame.size)
            
            let positionDelta = CGPoint(x: backgroundFrame.minX - previousBackgroundFrame.minX, y: backgroundFrame.minY - previousBackgroundFrame.minY)
            
            transition.animateOffsetAdditive(node: self.historyBackgroundNode, offset: positionDelta.y)
        }
        
        if self.hasAnyHistoryMessages != previousHasAnyHistoryMessages {
            self.updatePresentationData(self.presentationData)
        }
    }
    
    private func transitionToUpdatedHistoryNode(atMessage messageId: EngineMessage.Id) {
        let tagMask: EngineMessage.Tags
        switch self.type {
            case .music:
                tagMask = .music
            case .voice:
                tagMask = .voiceOrInstantVideo
            case .file:
                tagMask = .file
        }
        
        let chatLocationContextHolder = Atomic<ChatLocationContextHolder?>(value: nil)
        let historyNode = ChatHistoryListNodeImpl(
            context: self.context,
            updatedPresentationData: (self.context.sharedContext.currentPresentationData.with({ $0 }), self.context.sharedContext.presentationData),
            systemStyle: .glass,
            chatLocation: self.chatLocation,
            chatLocationContextHolder: chatLocationContextHolder,
            adMessagesContext: nil,
            tag: .tag(tagMask),
            source: self.source,
            subject: .message(id: .id(messageId), highlight: ChatControllerSubject.MessageHighlight(quote: nil), timecode: nil, setupReply: false),
            controllerInteraction: self.controllerInteraction,
            selectedMessages: .single(nil),
            mode: .list(reversed: self.currentIsReversed, reverseGroups: !self.currentIsReversed, displayHeaders: .none, hintLinks: false, isGlobalSearch: self.isGlobalSearch, isMusicPlaylist: true),
            isChatPreview: false,
            messageTransitionNode: { return nil
            }
        )
        historyNode.clipsToBounds = true
        historyNode.preloadPages = true
        historyNode.stackFromBottom = true
        historyNode.areContentAnimationsEnabled = true
        historyNode.updateFloatingHeaderOffset = { [weak self] offset, _ in
            self?.replacementHistoryNodeFloatingOffset = offset
        }
        self.replacementHistoryNodeFloatingOffset = nil
        self.replacementHistoryNode = historyNode
        if let layout = self.validLayout {
            let list = self.playlistLayout(layout, controlsHeight: self.controlsNode.frame.height)
            historyNode.frame = list.frame
            let updateSizeAndInsets = ListViewUpdateSizeAndInsets(size: list.frame.size, insets: list.insets, itemOffsetInsets: list.insets, duration: 0.0, curve: .Default(duration: nil))
            historyNode.updateLayout(transition: .immediate, updateSizeAndInsets: updateSizeAndInsets)
        }
        self.replacementHistoryNodeReadyDisposable.set((historyNode.historyState.get() |> take(1) |> deliverOnMainQueue).startStrict(next: { [weak self] _ in
            if let strongSelf = self {
                strongSelf.replaceWithReadyUpdatedHistoryNode()
            }
        }))
    }
    
    private func replaceWithReadyUpdatedHistoryNode() {
        if let replacementHistoryNode = self.replacementHistoryNode {
            self.replacementHistoryNode = nil
            
            let previousHistoryNode = self.historyNode
            previousHistoryNode.disconnect()
            self.contentNode.insertSubnode(replacementHistoryNode, belowSubnode: self.historyNode)
            self.historyNode = replacementHistoryNode
            self.setupReordering()
            self.updateHistoryContentOffset(replacementHistoryNode.visibleContentOffset(), transition: .immediate)
            
            if let offset = self.replacementHistoryNodeFloatingOffset, let previousOffset = self.floatingHeaderOffset {
                let offsetDelta = offset - previousOffset
                 
                let previousBackgroundNode = ASDisplayNode()
                previousBackgroundNode.isLayerBacked = true
                previousBackgroundNode.backgroundColor = self.historyBackgroundContentNode.backgroundColor
                self.contentNode.insertSubnode(previousBackgroundNode, belowSubnode: previousHistoryNode)
                previousBackgroundNode.frame = self.historyBackgroundNode.frame
                
                self.updateFloatingHeaderOffset(offset: offset, transition: .animated(duration: 0.4, curve: .spring))
                previousHistoryNode.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, removeOnCompletion: false, completion: { [weak previousHistoryNode] _ in
                    previousHistoryNode?.removeFromSupernode()
                })
                previousHistoryNode.layer.animatePosition(from: CGPoint(), to: CGPoint(x: 0.0, y: offsetDelta), duration: 0.4, timingFunction: kCAMediaTimingFunctionSpring, removeOnCompletion: true, additive: true)
                previousBackgroundNode.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, removeOnCompletion: false, completion: { [weak previousBackgroundNode] _ in
                    previousBackgroundNode?.removeFromSupernode()
                })
                self.historyNode.layer.animatePosition(from: CGPoint(x: 0.0, y: -offsetDelta), to: CGPoint(), duration: 0.4, timingFunction: kCAMediaTimingFunctionSpring, removeOnCompletion: true, additive: true)
            } else {
                previousHistoryNode.removeFromSupernode()
            }
            
            self.historyNode.updateFloatingHeaderOffset = { [weak self] offset, transition in
                if let strongSelf = self {
                    strongSelf.updateFloatingHeaderOffset(offset: offset, transition: transition)
                }
            }
            self.historyNode.contentPositionChanged = { [weak self] offset in
                self?.updateHistoryContentOffset(offset, transition: .immediate)
            }
            
            self.historyNode.endedInteractiveDragging = { [weak self] _ in
                guard let strongSelf = self else {
                    return
                }
                switch strongSelf.historyNode.visibleContentOffset() {
                case let .known(value):
                    if let playlistLocation = strongSelf.playlistLocation as? PeerMessagesPlaylistLocation, case let .savedMusic(_, _, canReorder) = playlistLocation, canReorder {

                    } else {
                        if value <= -10.0 {
                            strongSelf.requestDismiss()
                        }
                    }
                default:
                    break
                }
            }
            
            self.historyNode.beganInteractiveDragging = { [weak self] _ in
                self?.controlsNode.collapse()
            }
            
            if let layout = self.validLayout {
                let list = self.playlistLayout(layout, controlsHeight: self.controlsNode.frame.height)
                self.historyNode.frame = list.frame
                let updateSizeAndInsets = ListViewUpdateSizeAndInsets(size: list.frame.size, insets: list.insets, itemOffsetInsets: list.insets, duration: 0.0, curve: .Default(duration: nil))
                self.historyNode.updateLayout(transition: .immediate, updateSizeAndInsets: updateSizeAndInsets)
                
                self.historyNode.recursivelyEnsureDisplaySynchronously(true)
            }
            
            self.replacementHistoryNodeFloatingOffset = nil
            self.updateHistoryContentOffset(self.historyNode.visibleContentOffset(), transition: .immediate)
        }
    }
    
    private func openMessageContextMenu(message: EngineRawMessage, node: ASDisplayNode, frame: CGRect, recognizer: TapLongTapOrDoubleTapGestureRecognizer? = nil, gesture: ContextGesture? = nil, location: CGPoint? = nil) {
        guard let node = node as? ContextExtractedContentContainingNode, let peer = message.peers[message.id.peerId].flatMap({ PeerReference($0) }), let file = message.effectiveMedia.first(where: { $0 is TelegramMediaFile}) as? TelegramMediaFile else {
            return
        }
        let context = self.context
        let presentationData = self.presentationData
        let source: ContextContentSource = .extracted(OverlayAudioPlayerContextExtractedContentSource(contentNode: node))
        let fileReference: FileMediaReference = message.id.namespace == Namespaces.Message.Local ? .savedMusic(peer: peer, media: file) : .message(message: MessageReference(message), media: file)
        
        let canSaveToProfile = !(self.savedIds?.contains(file.fileId.id) == true)
        let canSaveToSavedMessages = message.id.peerId != self.context.account.peerId || message.id.namespace == Namespaces.Message.Local
        
        let _ = (context.sharedContext.chatAvailableMessageActions(engine: context.engine, accountPeerId: context.account.peerId, messageIds: [message.id], keepUpdated: false)
        |> deliverOnMainQueue).startStandalone(next: { [weak self] actions in
            guard let self else {
                return
            }
            
            var items: [ContextMenuItem] = []
            if canSaveToProfile || canSaveToSavedMessages {
                items.append(
                    .action(ContextMenuActionItem(text: presentationData.strings.MediaPlayer_ContextMenu_SaveTo, icon: { theme in return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/DownloadTone"), color: theme.contextMenu.primaryColor) }, action: { [weak self] c, _ in
                        if let self {
                            var subActions: [ContextMenuItem] = []
                            subActions.append(
                                .action(ContextMenuActionItem(text: presentationData.strings.Common_Back, icon: { theme in return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Back"), color: theme.contextMenu.primaryColor) }, iconPosition: .left, action: { c, _ in
                                    c?.popItems()
                                }))
                            )
                            subActions.append(.separator)
                            
                            if canSaveToProfile {
                                subActions.append(
                                    .action(ContextMenuActionItem(text: presentationData.strings.MediaPlayer_ContextMenu_SaveTo_Profile, icon: { theme in return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/User"), color: theme.contextMenu.primaryColor) }, action: { [weak self] _, f in
                                        f(.default)
                                        
                                        if let self {
                                            self.addToSavedMusic(file: fileReference)
                                        }
                                    }))
                                )
                            }
                            
                            if canSaveToSavedMessages {
                                subActions.append(
                                    .action(ContextMenuActionItem(text: presentationData.strings.MediaPlayer_ContextMenu_SaveTo_SavedMessages, icon: { theme in return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Fave"), color: theme.contextMenu.primaryColor) }, action: { [weak self] _, f in
                                        f(.default)
                                        
                                        if let self {
                                            self.forwardToSavedMessages(file: fileReference)
                                        }
                                    }))
                                )
                            }
                            
                            subActions.append(
                                .action(ContextMenuActionItem(text: presentationData.strings.MediaPlayer_ContextMenu_SaveTo_Files, icon: { theme in return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Save"), color: theme.contextMenu.primaryColor) }, action: { [weak self] _, f in
                                    f(.default)
                                    
                                    if let self {
                                        let disposable: MetaDisposable
                                        if let current = self.saveMediaDisposable {
                                            disposable = current
                                        } else {
                                            disposable = MetaDisposable()
                                            self.saveMediaDisposable = disposable
                                        }
                                        disposable.set(
                                            saveMediaToFiles(context: context, fileReference: fileReference, present: { [weak self] c, a in
                                                if let self, let controller = (self.getParentController() as? OverlayAudioPlayerControllerImpl) {
                                                    controller.present(c, in: .window(.root), with: a)
                                                }
                                            })
                                        )
                                    }
                                }))
                            )
                            
                            let noAction: ((ContextMenuActionItem.Action) -> Void)? = nil
                            subActions.append(
                                .action(ContextMenuActionItem(text: presentationData.strings.MediaPlayer_ContextMenu_SaveTo_Info, textLayout: .multiline, textFont: .small, icon: { _ in return nil }, action: noAction))
                            )

                            c?.pushItems(items: .single(ContextController.Items(content: .list(subActions))))
                        }
                    }))
                )
            } else {
                items.append(.action(ContextMenuActionItem(text: presentationData.strings.MediaPlayer_ContextMenu_SaveToFiles, icon: { theme in
                    return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Save"), color: theme.actionSheet.primaryTextColor)
                }, action: { [weak self] _, f in
                    f(.default)
                    
                    if let self {
                        let disposable: MetaDisposable
                        if let current = self.saveMediaDisposable {
                            disposable = current
                        } else {
                            disposable = MetaDisposable()
                            self.saveMediaDisposable = disposable
                        }
                        disposable.set(
                            saveMediaToFiles(context: context, fileReference: fileReference, present: { [weak self] c, a in
                                if let self, let controller = (self.getParentController() as? OverlayAudioPlayerControllerImpl) {
                                    controller.present(c, in: .window(.root), with: a)
                                }
                            })
                        )
                    }
                })))
            }
            
            var addedSeparator = false
            
            if message.id.namespace == Namespaces.Message.Cloud {
                if !addedSeparator {
                    items.append(.separator)
                    addedSeparator = true
                }
                items.append(
                    .action(ContextMenuActionItem(text: presentationData.strings.MediaPlayer_ContextMenu_ShowInChat, icon: { theme in return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/GoToMessage"), color: theme.contextMenu.primaryColor) }, action: { [weak self] _, f in
                        f(.dismissWithoutContent)
                        
                        guard let self else {
                            return
                        }
                        context.sharedContext.navigateToChat(accountId: context.account.id, peerId: message.id.peerId, messageId: message.id)
                        self.requestDismiss()
                    }))
                )
            }
            
            var canDelete = false
            if case .custom = self.source {
                if self.savedIds?.contains(file.fileId.id) == true {
                    canDelete = true
                }
            } else if let peer = message.peers[message.id.peerId] {
                if peer is TelegramUser || peer is TelegramSecretChat {
                    canDelete = true
                } else if let _ = peer as? TelegramGroup {
                    canDelete = true
                } else if let channel = peer as? TelegramChannel {
                    if message.flags.contains(.Incoming) {
                        canDelete = channel.hasPermission(.deleteAllMessages)
                    } else {
                        canDelete = true
                    }
                } else {
                    canDelete = false
                }
            } else {
                canDelete = false
            }
            
            if canDelete {
                if !addedSeparator {
                    items.append(.separator)
                    addedSeparator = true
                }
                var actionTitle = presentationData.strings.MediaPlayer_ContextMenu_Delete
                if case .custom = self.source {
                    actionTitle = presentationData.strings.MediaPlayer_ContextMenu_Remove
                }
                items.append(
                    .action(ContextMenuActionItem(text: actionTitle, textColor: .destructive, icon: { theme in return generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Delete"), color: theme.contextMenu.destructiveColor) }, action: { [weak self] c, f in
                        guard let self else {
                            return
                        }
                        if message.id.namespace == Namespaces.Message.Local {
                            f(.default)
                            self.removeFromSavedMusic(file: fileReference)
                        } else {
                            c?.setItems(context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: message.id.peerId))
                            |> map { peer -> ContextController.Items in
                                var items: [ContextMenuItem] = []
                                let messageIds = [message.id]
                                
                                if let peer {
                                    var personalPeerName: String?
                                    var isChannel = false
                                    if case let .user(user) = peer {
                                        personalPeerName = EnginePeer(user).compactDisplayTitle
                                    } else if case let .channel(channel) = peer, case .broadcast = channel.info {
                                        isChannel = true
                                    }
                                    
                                    if actions.options.contains(.deleteGlobally) {
                                        let globalTitle: String
                                        if isChannel {
                                            globalTitle = presentationData.strings.Conversation_DeleteMessagesForEveryone
                                        } else if let personalPeerName = personalPeerName {
                                            globalTitle = presentationData.strings.Conversation_DeleteMessagesFor(personalPeerName).string
                                        } else {
                                            globalTitle = presentationData.strings.Conversation_DeleteMessagesForEveryone
                                        }
                                        items.append(.action(ContextMenuActionItem(text: globalTitle, textColor: .destructive, icon: { _ in nil }, action: { c, f in
                                            c?.dismiss(completion: {
                                                let _ = context.engine.messages.deleteMessagesInteractively(messageIds: Array(messageIds), type: .forEveryone).startStandalone()
                                            })
                                        })))
                                    }
                                    
                                    if actions.options.contains(.deleteLocally) {
                                        var localOptionText = presentationData.strings.Conversation_DeleteMessagesForMe
                                        if context.account.peerId == message.id.peerId {
                                            if messageIds.count == 1 {
                                                localOptionText = presentationData.strings.Conversation_Moderate_Delete
                                            } else {
                                                localOptionText = presentationData.strings.Conversation_DeleteManyMessages
                                            }
                                        }
                                        items.append(.action(ContextMenuActionItem(text: localOptionText, textColor: .destructive, icon: { _ in nil }, action: { c, f in
                                            c?.dismiss(completion: {
                                                let _ = context.engine.messages.deleteMessagesInteractively(messageIds: Array(messageIds), type: .forLocalPeer).startStandalone()
                                            })
                                        })))
                                    }
                                }
                                
                                return ContextController.Items(content: .list(items))
                            }, minHeight: nil, animated: true)
                        }
                    }))
                )
            }
            
            guard !items.isEmpty else {
                return
            }
            
            let contextController = makeContextController(presentationData: presentationData, source: source, items: .single(ContextController.Items(content: .list(items))), recognizer: recognizer, gesture: gesture)
            self.getParentController()?.presentInGlobalOverlay(contextController)
        })
    }
}

private final class KyoAppleMusicMoreReferenceSource: ContextReferenceContentSource {
    private let sourceView: UIView

    init(sourceView: UIView) {
        self.sourceView = sourceView
    }

    func transitionInfo() -> ContextControllerReferenceViewInfo? {
        return ContextControllerReferenceViewInfo(referenceView: self.sourceView, contentAreaInScreenSpace: mainWindowScreenBounds)
    }
}

private final class OverlayAudioPlayerContextExtractedContentSource: ContextExtractedContentSource {
    let keepInPlace: Bool = false
    let ignoreContentTouches: Bool = false
    let blurBackground: Bool = true
    let additionalInsets = UIEdgeInsets(top: 0.0, left: 0.0, bottom: 80.0, right: 0.0)
    
    private let contentNode: ContextExtractedContentContainingNode
    
    init(contentNode: ContextExtractedContentContainingNode) {
        self.contentNode = contentNode
    }
    
    func takeView() -> ContextControllerTakeViewInfo? {
        return ContextControllerTakeViewInfo(containingItem: .node(self.contentNode), contentAreaInScreenSpace: mainWindowScreenBounds)
    }
    
    func putBack() -> ContextControllerPutBackViewInfo? {
        return ContextControllerPutBackViewInfo(contentAreaInScreenSpace: mainWindowScreenBounds)
    }
}

private func generateCollapseIcon(theme: PresentationTheme) -> UIImage? {
    return generateImage(CGSize(width: 36.0, height: 6.0), rotatedContext: { size, context in
        let bounds = CGRect(origin: CGPoint(), size: size)
        context.clear(bounds)
        
        let path = UIBezierPath(roundedRect: bounds, cornerRadius: 3.0)
        context.setFillColor(theme.list.controlSecondaryColor.cgColor)
        context.addPath(path.cgPath)
        context.fillPath()
    })
}

private func generateCornersImage(theme: PresentationTheme) -> UIImage? {
    return generateImage(CGSize(width: 56.0, height: 56.0), rotatedContext: { (size, context) in
        let bounds = CGRect(origin: CGPoint(), size: size)
        context.setFillColor(theme.list.modalBlocksBackgroundColor.cgColor)
        context.fill(bounds)
        
        context.setBlendMode(.clear)
        
        var corners: UIRectCorner = []
        corners.insert(.topLeft)
        corners.insert(.topRight)
        
        let cornerRadius: CGFloat = 26.0
        let path = UIBezierPath(roundedRect: bounds.offsetBy(dx: 0.0, dy: 1.0), byRoundingCorners: corners, cornerRadii: CGSize(width: cornerRadius, height: cornerRadius))
        context.addPath(path.cgPath)
        context.fillPath()
    })?.stretchableImage(withLeftCapWidth: 28, topCapHeight: 28)
}
