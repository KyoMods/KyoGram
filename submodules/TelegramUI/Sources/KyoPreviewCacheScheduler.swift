import Foundation
import AccountContext
import KyoSettings
import TelegramCore
import SwiftSignalKit

final class KyoPreviewCacheScheduler {
    private let observing = MetaDisposable()
    private let cleanup = MetaDisposable()
    private struct Run {
        let id = UUID()
        let interval: KyoPreviewCleanupInterval
        let categories: Set<KyoPreviewCleanupCategory>
    }

    private var running: Run?

    init(context: AccountContext) {
        let updates = Signal<Void, NoError> { subscriber in
            let observer = NotificationCenter.default.addObserver(forName: KyoPreviewCachePreferences.didChange, object: nil, queue: .main) { _ in
                subscriber.putNext(())
            }
            subscriber.putNext(())
            return ActionDisposable { NotificationCenter.default.removeObserver(observer) }
        }
        self.observing.set((combineLatest(context.sharedContext.applicationBindings.applicationInForeground, context.sharedContext.appLockContext.isPasscodeLocked, updates)
        |> deliverOnMainQueue).startStrict(next: { [weak self, weak context] foreground, locked, _ in
            guard let self, let context else { return }
            let preferences = KyoPreviewCachePreferences()
            let accountId = context.account.id.int64
            let selected = preferences.categories(accountId: accountId)
            let interval = preferences.interval(accountId: accountId)
            if let running = self.running, !foreground || locked || interval != running.interval || !running.categories.isSubset(of: selected) {
                self.running = nil
                self.cleanup.set(nil)
            }
            guard foreground, !locked, interval != .off, self.running == nil else { return }
            let now = Date()
            let due = preferences.claimDueCategories(accountId: accountId, now: now)
            if due.isEmpty { return }
            let running = Run(interval: interval, categories: due)
            self.running = running
            self.cleanup.set((kyoPrunePreviewCache(account: context.account, due: due, olderThan: now.addingTimeInterval(-7 * 24 * 60 * 60))
            |> deliverOnMainQueue).start(completed: { [weak self] in
                guard let self, self.running?.id == running.id else { return }
                self.running = nil
            }))
        }))
    }

    deinit {
        self.observing.dispose()
        self.cleanup.dispose()
    }
}
