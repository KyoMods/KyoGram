import Foundation
import SwiftSignalKit

/// Wait only for a successfully returned conversion path, never for the allocated
/// destination. Failure, empty completion, and expiry all leave the notification
/// without an audio attachment.
func notificationVoiceAttachmentPath(from conversion: Signal<String?, NoError>, timeoutSeconds: Double = 5.0) -> String? {
    guard timeoutSeconds > 0 else { return nil }
    let path = Atomic<String?>(value: nil)
    let finished = DispatchSemaphore(value: 0)
    let deadline = DispatchTime.now() + timeoutSeconds
    let disposable = (conversion |> take(1)).start(next: { value in
        _ = path.swap(value)
    }, completed: {
        finished.signal()
    })
    defer { disposable.dispose() }
    guard finished.wait(timeout: deadline) == .success else { return nil }
    return path.with { $0 }
}
