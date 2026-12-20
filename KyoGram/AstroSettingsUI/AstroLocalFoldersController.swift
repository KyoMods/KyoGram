import Foundation
import UIKit
import LocalAuthentication
import AccountContext
import AccountUtils
import AstroSettings
import Display
import ItemListUI
import Postbox
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore

private struct AstroFolderActions {
    let pick: (String) -> Void
    let editName: (String) -> Void
}

extension AstroFolderRow: ItemListNodeEntry {
    var section: ItemListSectionId { return 0 }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let args = arguments as! AstroFolderActions
        switch self.kind {
        case let .action(key, destructive):
            return ItemListActionItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: self.title, kind: destructive ? .destructive : .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: { args.pick(key) })
        case .info:
            return ItemListTextItem(presentationData: presentationData, text: .plain(self.title), sectionId: self.section)
        case let .name(value):
            return ItemListSingleLineInputItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: NSAttributedString(string: ""), text: value, placeholder: self.title, maxLength: 40, sectionId: self.section, textUpdated: args.editName, action: {})
        }
    }
}

private final class AstroFolderListController: ItemListController {
    private var lockObservers: [NSObjectProtocol] = []
    private var privacyCover: UIView?
    private(set) var isExpired = false

    var canActOnFolder: Bool {
        return !self.isExpired && self.isViewLoaded && self.view.window != nil && UIApplication.shared.applicationState == .active
    }

    func relockWhenBackgrounded() {
        let center = NotificationCenter.default
        self.lockObservers.append(center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.isViewLoaded, self.privacyCover == nil else { return }
            let cover = UIView(frame: self.view.bounds)
            cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            cover.backgroundColor = .systemBackground
            self.view.addSubview(cover)
            self.privacyCover = cover
        })
        self.lockObservers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isExpired = true
            self?.dismiss()
        })
        self.lockObservers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, !self.isExpired else { return }
            self.privacyCover?.removeFromSuperview()
            self.privacyCover = nil
        })
    }

    deinit {
        self.lockObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}

private func astroFolderPage(context: AccountContext, title: String, rows: Signal<[AstroFolderRow], NoError>, actions: AstroFolderActions) -> AstroFolderListController {
    let state = combineLatest(context.sharedContext.presentationData, rows)
    |> map { presentation, rows -> (ItemListControllerState, (ItemListNodeState, AstroFolderActions)) in
        let data = ItemListPresentationData(presentation)
        return (ItemListControllerState(presentationData: data, title: .text(title), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: rows, style: .blocks), actions))
    }
    return AstroFolderListController(context: context, state: state)
}

private func astroFolderAuth(context: AccountContext, owner: AstroFolderListController, reason: String, result: @escaping (Bool) -> Void) {
    let auth = LAContext()
    var error: NSError?
    guard owner.canActOnFolder, auth.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
        result(false)
        return
    }

    let center = NotificationCenter.default
    let accountId = context.account.id
    var ended = false
    var backgroundObserver: NSObjectProtocol?
    var activeObserver: NSObjectProtocol?
    func finish(_ allowed: Bool) {
        guard !ended else { return }
        ended = true
        if let backgroundObserver { center.removeObserver(backgroundObserver) }
        if let activeObserver { center.removeObserver(activeObserver) }
        auth.invalidate()
        result(allowed)
    }
    func verify(_ owner: AstroFolderListController?) {
        guard !ended, let owner, owner.canActOnFolder,
              owner.navigationController?.topViewController === owner else {
            finish(false)
            return
        }
        let _ = (context.sharedContext.activeAccountContexts
        |> take(1)
        |> deliverOnMainQueue).startStandalone(next: { [weak owner] accounts in
            guard !ended, let owner, owner.canActOnFolder, owner.navigationController?.topViewController === owner,
                  accounts.primary?.account.id == accountId else {
                finish(false)
                return
            }
            finish(true)
        })
    }

    backgroundObserver = center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
        finish(false)
    }
    auth.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { [weak owner] success, _ in
        Queue.mainQueue().async {
            guard !ended, success, UIApplication.shared.applicationState != .background else {
                finish(false)
                return
            }
            // Face ID itself can make the app briefly inactive. Wait for the
            // active state, but never let a response cross a background event.
            if UIApplication.shared.applicationState == .inactive {
                activeObserver = center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak owner] _ in
                    verify(owner)
                }
            } else {
                verify(owner)
            }
        }
    }
}

private extension AstroSmartFolder {
    func title(_ tr: (String, String) -> String) -> String {
        switch self {
        case .unreadPrivate: return tr("Unread Private Chats", "Непрочитанные личные чаты")
        case .mentions: return tr("Unread Mentions", "Непрочитанные упоминания")
        case .awaitingReply: return tr("Private Chats Awaiting Your Reply", "Личные чаты без вашего ответа")
        }
    }
}

func astroLocalFoldersController(context: AccountContext) -> ViewController {
    let tr = AstroSettingsLanguage(languageCode: context.sharedContext.currentPresentationData.with { $0.strings.astroSettingsLanguageCode }).text
    let accountId = context.account.id.int64
    let store = AstroLocalFolders()
    let folders = ValuePromise(store.folders(accountId: accountId), ignoreRepeated: true)
    let name = ValuePromise("", ignoreRepeated: true)
    var proposedName = ""
    var latestFolders = store.folders(accountId: accountId)
    weak var owner: AstroFolderListController?
    let refresh: ([AstroLocalFolder]) -> Void = { values in
        latestFolders = values
        folders.set(values)
    }
    let rows = combineLatest(folders.get(), name.get())
    |> map { folders, name -> [AstroFolderRow] in
        var rows: [AstroFolderRow] = []
        func add(_ title: String, _ kind: AstroFolderRow.Kind) {
            rows.append(AstroFolderRow(order: rows.count, title: title, kind: kind))
        }
        add(tr("Chats Across Accounts", "Чаты всех аккаунтов"), .action("all-accounts", false))
        for kind in AstroSmartFolder.allCases { add(kind.title(tr), .action(kind.rawValue, false)) }
        for folder in folders { add(folder.title + (folder.requiresOwnerAuthentication ? "  🔒" : ""), .action(folder.id.uuidString, false)) }
        add(tr("New local folder name", "Название новой папки"), .name(name))
        add(tr("Create Local Folder", "Создать локальную папку"), .action("create", false))
        add(tr("Folders are only stored on this device. A folder lock protects that folder's view, not the chats elsewhere in Telegram.", "Папки хранятся только на этом устройстве. Блокировка защищает саму папку, но не закрывает доступ к чатам в других разделах Telegram."), .info(.localFolderGuidance))
        return rows
    }
    let actions = AstroFolderActions(pick: { key in
        guard let controller = owner, controller.canActOnFolder else { return }
        if key == "all-accounts" {
            controller.push(astroAllAccountsChatController(context: context))
            return
        }
        if let kind = AstroSmartFolder(rawValue: key) {
            controller.push(astroSmartFolderController(context: context, kind: kind))
            return
        }

        if key == "create" {
            let title = AstroLocalFolders.title(proposedName)
            guard !title.isEmpty else { return }
            let folder = AstroLocalFolder(title: title)
            let values = store.write(folder, accountId: accountId)
            refresh(values)
            guard values.contains(where: { $0.id == folder.id }) else { return }
            name.set("")
            proposedName = ""
            controller.push(astroLocalFolderEditor(context: context, folder: folder, store: store, refresh: refresh))
            return
        }
        guard let id = UUID(uuidString: key), let folder = latestFolders.first(where: { $0.id == id }) else { return }
        if folder.requiresOwnerAuthentication {
            astroFolderAuth(context: context, owner: controller, reason: tr("Unlock this local chat folder.", "Разблокируйте эту папку с чатами.")) { [weak controller] opened in
                guard opened, let controller, controller.view.window != nil,
                      controller.navigationController?.topViewController === controller,
                      let current = store.folders(accountId: accountId).first(where: { $0.id == id }) else { return }
                controller.push(astroLocalFolderEditor(context: context, folder: current, store: store, refresh: refresh))
            }
        } else {
            controller.push(astroLocalFolderEditor(context: context, folder: folder, store: store, refresh: refresh))
        }
    }, editName: { value in
        proposedName = value
        name.set(value)
    })
    let controller = astroFolderPage(context: context, title: tr("Local and Smart Folders", "Локальные и умные папки"), rows: rows, actions: actions)
    owner = controller
    return controller
}

private func astroLocalFolderEditor(context: AccountContext, folder: AstroLocalFolder, store: AstroLocalFolders, refresh: @escaping ([AstroLocalFolder]) -> Void) -> ViewController {
    let tr = AstroSettingsLanguage(languageCode: context.sharedContext.currentPresentationData.with { $0.strings.astroSettingsLanguageCode }).text
    let accountId = context.account.id.int64
    let state = ValuePromise(folder, ignoreRepeated: true)
    let nameDraft = ValuePromise(folder.title, ignoreRepeated: true)
    var pendingName = folder.title
    var current = folder
    var names: [Int64: EnginePeer] = [:]
    weak var owner: AstroFolderListController?
    let save: (AstroLocalFolder) -> Void = { edited in
        guard let saved = store.write(edited, accountId: accountId).first(where: { $0.id == edited.id }) else { return }
        current = saved
        state.set(saved)
        refresh(store.folders(accountId: accountId))
    }

    let rows = combineLatest(state.get(), nameDraft.get())
    |> mapToSignal { folder, draft in
        let ids = folder.peerIds.map { EnginePeer.Id($0) }
        let peers: Signal<[EnginePeer?], NoError> = ids.isEmpty ? .single([]) : context.engine.data.get(EngineDataList(ids.map(TelegramEngine.EngineData.Item.Peer.Peer.init(id:))))
        return peers
        |> deliverOnMainQueue
        |> map { result -> [AstroFolderRow] in
            names.removeAll()
            for peer in result.compactMap({ $0 }) {
                if case .secretChat = peer { continue }
                names[peer.id.toInt64()] = peer
            }
            var rows: [AstroFolderRow] = []
            func add(_ title: String, _ kind: AstroFolderRow.Kind) {
                rows.append(AstroFolderRow(order: rows.count, title: title, kind: kind))
            }
            add(tr("Folder name", "Название папки"), .name(draft))
            if !AstroLocalFolders.title(draft).isEmpty && AstroLocalFolders.title(draft) != folder.title {
                add(tr("Save Folder Name", "Сохранить название"), .action("rename", false))
            }
            add(tr("Add Chat", "Добавить чат"), .action("add", false))
            add(folder.requiresOwnerAuthentication ? tr("Turn Off Folder Lock", "Отключить блокировку папки") : tr("Protect Folder with Device Authentication", "Включить блокировку папки"), .action("lock", false))
            for id in folder.peerIds {
                let peer = names[id]
                if let peer { add(peer.compactDisplayTitle, .action("open:\(id)", false)) }
                add(peer.map { tr("Remove \($0.compactDisplayTitle) from Folder", "Убрать «\($0.compactDisplayTitle)» из папки") } ?? tr("Remove Unavailable Chat", "Убрать недоступный чат"), .action("remove:\(id)", true))
            }
            add(tr("Delete Local Folder", "Удалить локальную папку"), .action("delete", true))
            return rows
        }
    }

    let actions = AstroFolderActions(pick: { key in
        guard let controller = owner, controller.canActOnFolder else { return }
        if key == "rename" {
            let title = AstroLocalFolders.title(pendingName)
            guard !title.isEmpty else { return }
            var edited = current
            edited.title = title
            save(edited)
            nameDraft.set(title)
        } else if key == "add" {
            let select = context.sharedContext.makePeerSelectionController(PeerSelectionControllerParams(context: context, filter: [.excludeSecretChats, .doNotSearchMessages], hasGlobalSearch: false, title: tr("Add Chat to Folder", "Добавить чат в папку"), excludedPeerIds: Set(current.peerIds.map { EnginePeer.Id($0) })))
            select.peerSelected = { [weak controller, weak select] peer, _ in
                guard let controller, !controller.isExpired, UIApplication.shared.applicationState == .active,
                      let select, select.isViewLoaded, select.view.window != nil else { return }
                if case .secretChat = peer { return }
                var edited = current
                edited.peerIds.append(peer.id.toInt64())
                save(edited)
                select.dismiss()
            }
            controller.push(select)
        } else if key == "lock" {
            let reason = current.requiresOwnerAuthentication ? tr("Turn off the lock for this local folder.", "Подтвердите отключение блокировки папки.") : tr("Protect this local folder with your device passcode or Face ID.", "Подтвердите защиту папки код-паролем устройства или с помощью Face ID.")
            astroFolderAuth(context: context, owner: controller, reason: reason) { [weak controller] authenticated in
                guard authenticated, let controller, controller.view.window != nil,
                      controller.navigationController?.topViewController === controller else { return }
                var edited = current
                edited.requiresOwnerAuthentication.toggle()
                save(edited)
                controller.dismiss()
            }
        } else if key == "delete" {
            controller.present(textAlertController(context: context, title: tr("Delete Local Folder?", "Удалить локальную папку?"), text: tr("Chats will not be deleted.", "Сами чаты останутся."), actions: [
                TextAlertAction(type: .genericAction, title: tr("Cancel", "Отмена"), action: {}),
                TextAlertAction(type: .destructiveAction, title: tr("Delete Folder", "Удалить папку"), action: { [weak controller] in
                    guard let controller, controller.canActOnFolder else { return }
                    refresh(store.remove(current.id, accountId: accountId))
                    controller.dismiss()
                })
            ]), in: .window(.root))
        } else if key.hasPrefix("remove:"), let id = Int64(key.dropFirst("remove:".count)) {
            var edited = current
            edited.peerIds.removeAll { $0 == id }
            save(edited)
        } else if key.hasPrefix("open:"), let id = Int64(key.dropFirst("open:".count)), let peer = names[id] {
            controller.push(context.sharedContext.makeChatController(context: context, chatLocation: .peer(id: peer.id), subject: nil, botStart: nil, mode: .standard(.default), params: nil))
        }
    }, editName: { text in
        guard owner?.canActOnFolder == true else { return }
        pendingName = text
        nameDraft.set(text)
    })

    let controller = astroFolderPage(context: context, title: tr("Local Folder", "Локальная папка"), rows: rows, actions: actions)
    owner = controller
    if folder.requiresOwnerAuthentication {
        controller.relockWhenBackgrounded()
    }
    return controller
}

private func astroSmartFolderController(context: AccountContext, kind: AstroSmartFolder) -> ViewController {
    let tr = AstroSettingsLanguage(languageCode: context.sharedContext.currentPresentationData.with { $0.strings.astroSettingsLanguageCode }).text
    weak var owner: AstroFolderListController?
    var peers: [String: EnginePeer] = [:]
    let rows = combineLatest(
        context.sharedContext.subscribeChatListData(context: context, location: .chatList(groupId: .root)),
        context.sharedContext.subscribeChatListData(context: context, location: .chatList(groupId: .archive))
    )
    |> deliverOnMainQueue
    |> map { root, archive -> [AstroFolderRow] in
        peers.removeAll()
        var rows: [AstroFolderRow] = []
        for item in root.items + archive.items {
            guard let peer = item.renderedPeer.peer, peer.id != context.account.peerId else { continue }
            if case .secretChat = peer { continue }
            let isPrivate: Bool
            if case let .user(user) = peer { isPrivate = user.botInfo == nil } else { isPrivate = false }
            let lastMessage = item.messages.max(by: { $0.timestamp < $1.timestamp })
            let lastWasIncoming = lastMessage?.flags.contains(.Incoming) == true && lastMessage?.media.contains(where: { $0 is TelegramMediaAction }) != true
            guard kind.matches(isPrivate: isPrivate, unread: item.readCounters?.isUnread == true, mentioned: item.hasUnseenMentions, lastWasIncoming: lastWasIncoming) else { continue }
            let key = String(peer.id.toInt64())
            guard peers[key] == nil else { continue }
            peers[key] = peer
            rows.append(AstroFolderRow(order: rows.count, title: peer.compactDisplayTitle, kind: .action(key, false)))
        }
        if rows.isEmpty { rows.append(AstroFolderRow(order: 0, title: tr("No matching chats in the latest lists.", "Среди недавних чатов нет подходящих."), kind: .info(.noMatchingChats))) }
        rows.append(AstroFolderRow(order: rows.count, title: tr("Uses the recent chats available in Chats and Archive.", "Здесь учитываются недавние чаты из основного списка и архива."), kind: .info(.smartFolderGuidance)))
        return rows
    }
    let actions = AstroFolderActions(pick: { key in
        guard let controller = owner, let peer = peers[key] else { return }
        controller.push(context.sharedContext.makeChatController(context: context, chatLocation: .peer(id: peer.id), subject: nil, botStart: nil, mode: .standard(.default), params: nil))
    }, editName: { _ in })
    let controller = astroFolderPage(context: context, title: kind.title(tr), rows: rows, actions: actions)
    owner = controller
    return controller
}

private struct AstroAccountChatRow {
    let account: AccountContext
    let accountName: String
    let peer: EnginePeer
}

private func astroAllAccountsChatController(context: AccountContext) -> ViewController {
    let tr = AstroSettingsLanguage(languageCode: context.sharedContext.currentPresentationData.with { $0.strings.astroSettingsLanguageCode }).text
    weak var owner: AstroFolderListController?
    var targets: [String: AstroAccountChatRow] = [:]
    let accountItems = activeAccountsAndPeers(context: context, includePrimary: true)
    |> mapToSignal { _, accounts -> Signal<[[AstroAccountChatRow]], NoError> in
        let rows: [Signal<[AstroAccountChatRow], NoError>] = accounts.map { account, accountPeer, _ in
            let name = accountPeer.compactDisplayTitle
            return combineLatest(
                account.sharedContext.subscribeChatListData(context: account, location: .chatList(groupId: .root)),
                account.sharedContext.subscribeChatListData(context: account, location: .chatList(groupId: .archive))
            )
            |> map { root, archive in
                var seen = Set<EnginePeer.Id>()
                return (root.items + archive.items).compactMap { item in
                    guard let peer = item.renderedPeer.peer else { return nil }
                    if case .secretChat = peer { return nil }
                    guard seen.insert(peer.id).inserted else { return nil }
                    return AstroAccountChatRow(account: account, accountName: name, peer: peer)
                }
            }
        }
        return rows.isEmpty ? .single([]) : combineLatest(rows)
    }
    let rows = accountItems
    |> deliverOnMainQueue
    |> map { accounts -> [AstroFolderRow] in
        targets.removeAll()
        var rows: [AstroFolderRow] = []
        for items in accounts {
            guard let first = items.first else { continue }
            let accountTag = String(String(first.account.account.peerId.id._internalGetInt64Value()).suffix(4))
            rows.append(AstroFolderRow(order: rows.count, title: "\(first.accountName) · \(accountTag)", kind: .info(.accountHeading(first.account.account.id.int64))))
            for item in items {
                let key = AstroLocalFolders.accountChatKey(accountRecordId: item.account.account.id.int64, peerId: item.peer.id.toInt64())
                targets[key] = item
                rows.append(AstroFolderRow(order: rows.count, title: item.peer.compactDisplayTitle, kind: .action(key, false)))
            }
        }
        if rows.isEmpty { rows.append(AstroFolderRow(order: 0, title: tr("No recent chats across your accounts.", "В ваших аккаунтах пока нет недавних чатов."), kind: .info(.noRecentAccounts))) }
        return rows
    }
    let actions = AstroFolderActions(pick: { key in
        guard let controller = owner, controller.canActOnFolder, let target = targets[key] else { return }
        let accountId = target.account.account.id
        if accountId == context.account.id {
            context.sharedContext.astroOpenChatInAccount(accountId: accountId, peerId: target.peer.id)
        } else {
            controller.present(textAlertController(context: context, title: tr("Switch Account?", "Переключить аккаунт?"), text: tr("Open \(target.peer.compactDisplayTitle) as \(target.accountName)?", "Открыть чат «\(target.peer.compactDisplayTitle)» в аккаунте «\(target.accountName)»?"), actions: [
                TextAlertAction(type: .genericAction, title: tr("Cancel", "Отмена"), action: {}),
                TextAlertAction(type: .defaultAction, title: tr("Switch and Open", "Переключиться и открыть"), action: {
                    context.sharedContext.astroOpenChatInAccount(accountId: accountId, peerId: target.peer.id)
                })
            ]), in: .window(.root))
        }
    }, editName: { _ in })
    let controller = astroFolderPage(context: context, title: tr("Chats Across Accounts", "Чаты всех аккаунтов"), rows: rows, actions: actions)
    owner = controller
    return controller
}
