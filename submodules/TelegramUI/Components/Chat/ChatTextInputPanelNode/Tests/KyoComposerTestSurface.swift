import UIKit
import XCTest

/// Use the actual host's key window; a plain logic test has no UIApplication lifecycle.
@MainActor
func kyoComposerTestSurface(file: StaticString = #filePath, line: UInt = #line) throws -> UIView {
    func surface() -> UIView? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?.rootViewController?.viewIfLoaded
    }
    // A hosted XCTest can begin before SceneDelegate has mounted the root.
    // Yield only during host startup, never during the glyph's measured animation.
    let deadline = ProcessInfo.processInfo.systemUptime + 5.0
    while surface() == nil && ProcessInfo.processInfo.systemUptime < deadline {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
    }
    return try XCTUnwrap(surface(),
                         "ComposerHarness must have a key window with a mounted root view",
                         file: file, line: line)
}
