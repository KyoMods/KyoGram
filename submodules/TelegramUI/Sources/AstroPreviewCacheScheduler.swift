import Foundation
import AccountContext
import AstroSettings
import Postbox
import SwiftSignalKit

final class AstroPreviewCacheScheduler {
    private let observing = MetaDisposable()
    private let cleanup = MetaDisposable()
    private var runningCategories = Set<AstroPreviewCleanupCategory>()

    init(context: AccountContext) {
        let updates = Signal<Void, NoError> { subscriber in
            let observer = NotificationCenter.default.addObserver(forName: AstroPreviewCachePreferences.didChange, object: nil, queue: .main) { _ in
                subscriber.putNext(())
            }
            subscriber.putNext(())
            return ActionDisposable { NotificationCenter.default.removeObserver(observer) }
        }
        self.observing.set((combineLatest(context.sharedContext.applicationBindings.applicationInForeground, context.sharedContext.appLockContext.isPasscodeLocked, updates)
        |> deliverOnMainQueue).startStrict(next: { [weak self, weak context] foreground, locked, _ in
            guard let self, let context else { return }
            let preferences = AstroPreviewCachePreferences()
            let accountId = context.account.id.int64
            let selected = preferences.categories(accountId: accountId)
            if !foreground || locked || preferences.interval(accountId: accountId) == .off || !self.runningCategories.isSubset(of: selected) {
                self.cleanup.set(nil)
                self.runningCategories.removeAll()
                return
            }
            guard self.runningCategories.isEmpty else { return }
            let now = Date()
            let due = preferences.claimDueCategories(accountId: accountId, now: now)
            if due.isEmpty { return }
            let categories = Set(due.map { category -> MediaBoxDerivedPreviewCategory in
                switch category {
                case .videoFirstFrames: return .videoFirstFrames
                case .stickerFirstFrames: return .stickerFirstFrames
                }
            })
            self.runningCategories = due
            self.cleanup.set((context.account.postbox.mediaBox.pruneRegenerablePreviewCache(categories: categories, olderThan: now.addingTimeInterval(-7 * 24 * 60 * 60))
            |> deliverOnMainQueue).start(completed: { [weak self] in
                self?.runningCategories.removeAll()
            }))
        }))
    }

    deinit {
        self.observing.dispose()
        self.cleanup.dispose()
    }
}
