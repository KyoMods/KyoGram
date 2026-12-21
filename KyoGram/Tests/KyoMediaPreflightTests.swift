import AstroSettings
import AudioToolbox
import AVFoundation
import Foundation
import LocalAudioTranscription
import SwiftSignalKit
import XCTest

final class KyoMediaPreflightTests: XCTestCase {
    // Uses the same entry point as the Apple option in ChatMessageInteractiveFileNode.
    // These inputs must finish before asking for speech permissions or starting recognition.
    private func assertInvalidAudio(at url: URL, file: StaticString = #filePath, line: UInt = #line) {
        let rejected = expectation(description: "one invalidAudio result")
        rejected.assertForOverFulfill = true
        let completed = expectation(description: "subscription completed")
        completed.assertForOverFulfill = true
        let disposable = transcribeAudio(path: url.path, appLocale: "ru", baseLocale: "ru").start(
            next: { result in
                if case .failure(.invalidAudio) = result {
                    rejected.fulfill()
                } else {
                    XCTFail("Expected invalidAudio, got \(result)", file: file, line: line)
                    rejected.fulfill()
                }
            },
            completed: { completed.fulfill() }
        )
        defer { disposable.dispose() }
        wait(for: [rejected, completed], timeout: 5.0, enforceOrder: true)
    }

    private func temporaryURL(extension ext: String) -> URL {
        return FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext)
    }

    func testMissingVoiceFileReturnsInvalidAudioAndFinishes() {
        assertInvalidAudio(at: temporaryURL(extension: "m4a"))
    }

    func testTruncatedVoiceFileReturnsInvalidAudioAndFinishes() throws {
        let url = temporaryURL(extension: "m4a")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data([0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70]).write(to: url)
        assertInvalidAudio(at: url)
    }

    // Exercise the bytes written by the app and its actual System Sound Services
    // registration API. No playback, audio-session activation or microphone access.
    func testSelectableTouchSoundsDecodeAndRegisterWithSystemSoundServices() throws {
        XCTAssertNil(AstroTouchSoundChoice.off.waveData())
        for choice in [AstroTouchSoundChoice.softClick, .lowTap] {
            let url = temporaryURL(extension: "wav")
            defer { try? FileManager.default.removeItem(at: url) }
            try XCTUnwrap(choice.waveData()).write(to: url)
            let audio = try AVAudioFile(forReading: url)
            XCTAssertEqual(audio.length, choice == .softClick ? 720 : 1_080)
            XCTAssertEqual(audio.fileFormat.channelCount, 1)
            XCTAssertEqual(audio.fileFormat.sampleRate, 24_000)

            var sound: SystemSoundID = 0
            let status = AudioServicesCreateSystemSoundID(url as CFURL, &sound)
            XCTAssertEqual(status, noErr)
            if status == noErr {
                XCTAssertEqual(AudioServicesDisposeSystemSoundID(sound), noErr)
            }
        }
    }
}
