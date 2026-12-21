import SwiftSignalKit

public enum AppleSpeechAudioReadiness {
    case downloading
    case complete(String)
    case unavailable
}

/// Only an intact local file is offered to Speech. A missing file starts the caller's
/// ordinary download once; a cached file never needs it. File and download callbacks
/// are serialized on `queue`, and either terminal outcome disposes both subscriptions.
public func waitForAppleSpeechAudioPath<Value, Failure>(readiness: Signal<AppleSpeechAudioReadiness, NoError>, download: Signal<Value, Failure>, queue: Queue, deadline: Double) -> Signal<String?, NoError> {
    let path = Signal<String?, NoError> { subscriber in
        let readinessDisposable = MetaDisposable()
        let downloadDisposable = MetaDisposable()
        let disposables = DisposableSet()
        disposables.add(readinessDisposable)
        disposables.add(downloadDisposable)
        var startedDownload = false
        var finished = false

        func finish(_ path: String?) {
            guard !finished else { return }
            finished = true
            disposables.dispose()
            subscriber.putNext(path)
            subscriber.putCompletion()
        }
        readinessDisposable.set((readiness |> deliverOn(queue)).start(next: { state in
            guard !finished else { return }
            switch state {
            case let .complete(path):
                finish(path)
            case .unavailable:
                finish(nil)
            case .downloading:
                guard !startedDownload else { return }
                startedDownload = true
                // Download completion can precede the cache's terminal update.
                downloadDisposable.set((download |> deliverOn(queue)).start(error: { _ in finish(nil) }))
            }
        }, completed: {
            finish(nil)
        }))
        return disposables
    }
    return path |> timeout(deadline, queue: queue, alternate: .single(nil))
}
