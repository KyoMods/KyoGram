import Foundation
import AccountContext
import AstroSettings
import ContextUI
import Display
import Postbox
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import UndoUI

private func astroEligibleDevicePinIndex(_ transaction: Transaction, peerId: PeerId) -> ChatListIndex? {
    guard !peerId.isRepliesOrVerificationCodes,
          astroHistoryAllowsPeer(transaction: transaction, peerId: peerId),
          let (group, index) = transaction.getPeerChatListIndex(peerId),
          group == .root else {
        return nil
    }
    return index
}

/// A separate local Postbox view retrieves exact referenced chats even if older than page one.
/// Its synthetic filter pins are never used as real indices or sent through Telegram.
func astroDevicePinnedChatItems(account: Account) -> Signal<[EngineChatList.Item], NoError> {
    let store = AstroDeviceChatPins.shared
    let accountId = account.id.int64
    let references = Signal<[Int64], NoError> { subscriber in
        let observation = NotificationCenter.default.addObserver(forName: AstroDeviceChatPins.changed, object: nil, queue: nil) { notification in
            if (notification.userInfo?["accountId"] as? Int64) == accountId {
                subscriber.putNext(store.peerIds(accountId: accountId))
            }
        }
        subscriber.putNext(store.peerIds(accountId: accountId))
        return ActionDisposable { NotificationCenter.default.removeObserver(observation) }
    }
    return references
    |> distinctUntilChanged
    |> mapToSignal { references -> Signal<[EngineChatList.Item], NoError> in
        guard !references.isEmpty else { return .single([]) }
        let peerIds = references.map { PeerId($0) }
        let predicate = ChatListFilterPredicate(includePeerIds: [], excludePeerIds: [], pinnedPeerIds: peerIds, messageTagSummary: nil, includeAdditionalPeerGroupIds: [], include: { _, _, _, _, _ in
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
                let order = AstroDeviceChatPins.displayOrder(references: store.peerIds(accountId: accountId), eligible: Set(eligible.keys), serverPinned: serverPinned)
                return order.compactMap { id -> EngineChatList.Item? in
                    guard let (item, index) = eligible[id] else { return nil }
                    return EngineChatList.Item(
                        id: item.id, index: .chatList(index), messages: item.messages, readCounters: item.readCounters,
                        isMuted: item.isMuted, draft: item.draft, threadData: item.threadData, renderedPeer: item.renderedPeer,
                        presence: item.presence, hasUnseenMentions: item.hasUnseenMentions, hasUnseenReactions: item.hasUnseenReactions,
                        hasUnseenPollVotes: item.hasUnseenPollVotes, forumTopicData: item.forumTopicData, topForumTopicItems: item.topForumTopicItems,
                        hasFailed: item.hasFailed, isContact: item.isContact, autoremoveTimeout: item.autoremoveTimeout, storyStats: item.storyStats,
                        displayAsTopicList: item.displayAsTopicList, isPremiumRequiredToMessage: item.isPremiumRequiredToMessage,
                        mediaDraftContentType: item.mediaDraftContentType
                    )
                }
            }
        }
    }
}

func astroDeviceChatPinMenuItems(context: AccountContext, peer: EnginePeer, isServerPinned: Bool, parentController: ViewController) -> [ContextMenuItem] {
    guard peer.id.namespace == Namespaces.Peer.CloudUser || peer.id.namespace == Namespaces.Peer.CloudGroup || peer.id.namespace == Namespaces.Peer.CloudChannel,
          !peer.id.isRepliesOrVerificationCodes else { return [] }
    let store = AstroDeviceChatPins.shared
    let accountId = context.account.id.int64
    let pins = store.peerIds(accountId: accountId)
    let id = peer.id.toInt64()
    let isPinned = pins.contains(id)
    let strings = context.sharedContext.currentPresentationData.with { $0.strings }
    var items: [ContextMenuItem] = []
    if !isServerPinned || isPinned {
        items.append(.action(ContextMenuActionItem(text: isPinned
            ? strings.kyoText("ChatList.DevicePin.Unpin", "Unpin on This Device", "Открепить на этом устройстве")
            : strings.kyoText("ChatList.DevicePin.Pin", "Pin on This Device", "Закрепить на этом устройстве"), icon: { _ in nil }, action: { [weak parentController] controller, dismiss in
            let apply = {
                guard let parentController else { return }
                if isPinned {
                    _ = store.setPinned(false, peerId: id, accountId: accountId)
                    return
                }
                let _ = (context.account.postbox.transaction { transaction in
                    guard let index = astroEligibleDevicePinIndex(transaction, peerId: peer.id) else { return false }
                    return index.pinningIndex == nil
                }
                |> deliverOnMainQueue).startStandalone(next: { [weak parentController] canPin in
                    guard let parentController else { return }
                    let result: AstroDeviceChatPins.Result = canPin ? store.setPinned(true, peerId: id, accountId: accountId) : .unavailable
                    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
                    let strings = presentationData.strings
                    let text: String
                    switch result {
                    case .saved: text = strings.kyoText("ChatList.DevicePin.Saved", "Pinned only on this device.", "Чат закреплён только на этом устройстве.")
                    case .limitReached: text = strings.kyoText("ChatList.DevicePin.LimitReached", "Device pin limit reached. Unpin another chat first.", "Достигнут лимит закреплений на устройстве. Сначала открепите другой чат.")
                    case .unavailable: text = strings.kyoText("ChatList.DevicePin.Unavailable", "This chat can’t be pinned on this device.", "Этот чат нельзя закрепить на данном устройстве.")
                    }
                    parentController.present(UndoOverlayController(presentationData: presentationData, content: .info(title: nil, text: text, timeout: nil, customUndoText: nil), elevatedLayout: false, action: { _ in return false }), in: .current)
                })
            }
            if let controller {
                controller.dismiss(completion: apply)
            } else {
                dismiss(.default)
                apply()
            }
        })))
    }
    if !pins.isEmpty {
        items.append(.action(ContextMenuActionItem(text: strings.kyoText("ChatList.DevicePin.ClearMenu", "Clear Device Pins…", "Снять локальные закрепления…"), icon: { _ in nil }, action: { [weak parentController] controller, _ in
            controller?.dismiss(completion: {
                guard let parentController else { return }
                let strings = context.sharedContext.currentPresentationData.with { $0.strings }
                parentController.present(textAlertController(context: context,
                    title: strings.kyoText("ChatList.DevicePin.ClearTitle", "Clear All Device Pins?", "Снять все локальные закрепления?"),
                    text: strings.kyoText("ChatList.DevicePin.ClearDescription", "This clears only the local shortcuts for this Telegram account. Synced Telegram pins stay as they are.", "Будут сняты только закрепления этого аккаунта на текущем устройстве. Закрепления, которые синхронизирует Telegram, не изменятся."),
                    actions: [
                    TextAlertAction(type: .genericAction, title: strings.Common_Cancel, action: {}),
                    TextAlertAction(type: .destructiveAction, title: strings.kyoText("ChatList.DevicePin.Clear", "Clear Device Pins", "Снять закрепления"), action: {
                        _ = store.clear(accountId: accountId)
                    })
                ]), in: .window(.root))
            })
        })))
    }
    return items
}
