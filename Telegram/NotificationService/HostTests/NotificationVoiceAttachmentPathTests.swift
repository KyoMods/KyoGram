import SwiftSignalKit
import XCTest

final class NotificationVoiceAttachmentPathTests: XCTestCase {
    func testUsesThePathReturnedBySuccessfulConversion() {
        XCTAssertEqual(
            notificationVoiceAttachmentPath(from: .single("/fixture/finished.m4a")),
            "/fixture/finished.m4a"
        )
    }

    func testFailureDoesNotProduceAnAttachmentPath() {
        XCTAssertNil(notificationVoiceAttachmentPath(from: .single(nil)))
    }

    func testEmptyCompletionDoesNotProduceAnAttachmentPath() {
        XCTAssertNil(notificationVoiceAttachmentPath(from: .complete()))
    }

    func testExpiredExtensionBudgetDoesNotStartConversion() {
        let starts = Atomic(value: 0)
        let conversion = Signal<String?, NoError> { subscriber in
            _ = starts.modify { $0 + 1 }
            subscriber.putNext("/fixture/finished.m4a")
            subscriber.putCompletion()
            return EmptyDisposable
        }
        XCTAssertNil(notificationVoiceAttachmentPath(from: conversion, timeoutSeconds: 0))
        XCTAssertNil(notificationVoiceAttachmentPath(from: conversion, timeoutSeconds: -1))
        XCTAssertEqual(starts.with { $0 }, 0)
    }

    func testTimeoutDisposesUnfinishedConversionWithoutProducingAnAttachmentPath() {
        let stops = Atomic(value: 0)
        let conversion = Signal<String?, NoError> { _ in
            return ActionDisposable { _ = stops.modify { $0 + 1 } }
        }
        XCTAssertNil(notificationVoiceAttachmentPath(from: conversion, timeoutSeconds: 0.02))
        XCTAssertEqual(stops.with { $0 }, 1)
    }

    func testIgnoresASecondPathAfterATerminalFailure() {
        let conversion = Signal<String?, NoError> { subscriber in
            subscriber.putNext(nil)
            subscriber.putNext("/fixture/late.m4a")
            subscriber.putCompletion()
            return EmptyDisposable
        }
        XCTAssertNil(notificationVoiceAttachmentPath(from: conversion))
    }
}
