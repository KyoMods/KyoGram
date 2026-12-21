import Foundation
import SwiftSignalKit

// Run with the production readiness source and SwiftSignalKit; no Speech permission,
// Apple model, network request, or voice recording is used by these fixtures.
@main
struct AppleSpeechAudioReadinessTests {
    enum DownloadError: Error { case failed }

    final class Fixture {
        let cache = ValuePipe<AppleSpeechAudioReadiness>()
        var starts = 0
        var cancellations = 0
        var fetchError: (() -> Void)?
        var fetchCompletion: (() -> Void)?
        var outcomes: [String?] = []
        var completed = false

        func run(deadline: Double = 0.8) -> Disposable {
            let fetch = Signal<Int, DownloadError> { subscriber in
                self.starts += 1
                self.fetchError = { subscriber.putError(.failed) }
                self.fetchCompletion = { subscriber.putCompletion() }
                return ActionDisposable {
                    self.cancellations += 1
                    self.fetchError = nil
                    self.fetchCompletion = nil
                }
            }
            return waitForAppleSpeechAudioPath(readiness: self.cache.signal(), download: fetch, queue: Queue.mainQueue(), deadline: deadline).start(next: { path in
                self.outcomes.append(path)
            }, completed: {
                self.completed = true
            })
        }
    }

    static func eventually(_ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(2.0)
        while !condition() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.005))
        }
        precondition(condition())
    }

    static func main() {
        do {
            let fixture = Fixture()
            let disposable = fixture.run()
            fixture.cache.putNext(.complete("cached.m4a"))
            eventually { fixture.completed }
            precondition(fixture.outcomes == ["cached.m4a"] && fixture.starts == 0)
            disposable.dispose()
        }
        do {
            let fixture = Fixture()
            let disposable = fixture.run()
            fixture.cache.putNext(.downloading)
            fixture.cache.putNext(.downloading)
            eventually { fixture.starts == 1 }
            fixture.fetchCompletion?()
            precondition(fixture.outcomes.isEmpty)
            fixture.cache.putNext(.complete("full.m4a"))
            eventually { fixture.completed }
            precondition(fixture.outcomes == ["full.m4a"] && fixture.starts == 1)
            disposable.dispose()
        }
        do {
            let fixture = Fixture()
            let disposable = fixture.run()
            fixture.cache.putNext(.downloading)
            eventually { fixture.starts == 1 }
            fixture.fetchError?()
            eventually { fixture.completed }
            fixture.cache.putNext(.complete("too-late.m4a"))
            precondition(fixture.outcomes == [nil] && fixture.cancellations == 1)
            disposable.dispose()
        }
        do {
            let fixture = Fixture()
            let disposable = fixture.run()
            fixture.cache.putNext(.downloading)
            eventually { fixture.starts == 1 }
            fixture.cache.putNext(.unavailable)
            eventually { fixture.completed }
            precondition(fixture.outcomes == [nil] && fixture.cancellations == 1)
            disposable.dispose()
        }
        do {
            let fixture = Fixture()
            let disposable = fixture.run(deadline: 0.04)
            fixture.cache.putNext(.downloading)
            eventually { fixture.completed }
            precondition(fixture.starts == 1 && fixture.outcomes == [nil] && fixture.cancellations == 1)
            disposable.dispose()
        }
        do {
            let fixture = Fixture()
            let disposable = fixture.run()
            fixture.cache.putNext(.downloading)
            eventually { fixture.starts == 1 }
            disposable.dispose()
            fixture.cache.putNext(.complete("cancelled.m4a"))
            precondition(!fixture.completed && fixture.outcomes.isEmpty && fixture.cancellations == 1)
        }
        print("6 Apple speech audio readiness cases passed")
    }
}
