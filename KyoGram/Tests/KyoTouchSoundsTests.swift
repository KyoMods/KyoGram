import KyoSettings
import Foundation
import XCTest

final class KyoTouchSoundsTests: XCTestCase {
    func testOffIsDefaultAndPreferenceDoesNotCrossAccountRecords() throws {
        let suite = "KyoTouchSoundsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoTouchSoundPreferences(defaults: defaults)
        XCTAssertEqual(settings.choice(accountId: 7), .off)
        settings.set(.softClick, accountId: 7)
        XCTAssertEqual(KyoTouchSoundPreferences(defaults: defaults).choice(accountId: 7), .softClick)
        XCTAssertEqual(settings.choice(accountId: 8), .off)
        settings.set(.off, accountId: 7)
        XCTAssertEqual(settings.choice(accountId: 7), .off)
    }

    func testDelayedAccountCallbacksAndRapidTapsDoNotPlayQueuedClicks() {
        var gate = KyoTouchSoundGate()
        XCTAssertTrue(gate.admit(requestedAt: 0.02, now: 0.03))
        XCTAssertFalse(gate.admit(requestedAt: 0.08, now: 0.10))
        XCTAssertTrue(gate.admit(requestedAt: 0.20, now: 0.22))
        XCTAssertFalse(gate.admit(requestedAt: 0.30, now: 1.00))
        XCTAssertFalse(gate.admit(requestedAt: 1.10, now: 1.00))
        XCTAssertTrue(gate.admit(requestedAt: 1.00, now: 1.00))
    }

    func testAnEarlierTapCannotPlayAfterANewerCallbackEvenWhenRateLimited() {
        var gate = KyoTouchSoundGate()
        XCTAssertTrue(gate.admit(requestedAt: 0.10, now: 0.11))
        XCTAssertFalse(gate.admit(requestedAt: 0.25, now: 0.26))
        // Earlier callback still within 350 ms and outside the previous sound interval.
        XCTAssertFalse(gate.admit(requestedAt: 0.20, now: 0.35))
        XCTAssertTrue(gate.admit(requestedAt: 0.36, now: 0.37))
        XCTAssertFalse(gate.admit(requestedAt: 0.36, now: 0.56))
    }

    func testPreviewDiagnosesTheExistingOutputRestriction() {
        for speakerOnly in [true, false] {
            XCTAssertEqual(KyoTouchSoundBlock.outputRestriction(audioIsBusy: true, usesBuiltInSpeakerOnly: speakerOnly), .audioBusy)
        }
        XCTAssertEqual(KyoTouchSoundBlock.outputRestriction(audioIsBusy: false, usesBuiltInSpeakerOnly: false), .nonSpeakerRoute)
        XCTAssertNil(KyoTouchSoundBlock.outputRestriction(audioIsBusy: false, usesBuiltInSpeakerOnly: true))
    }

    func testDistinctQuietWavesDecodeAsShortMonoPcm() throws {
        XCTAssertNil(KyoTouchSoundChoice.off.waveData())
        var seen = Set<Data>()
        let playable = KyoTouchSoundChoice.allCases.filter { $0 != .off }
        XCTAssertEqual(playable.count, 7)
        for choice in playable {
            let wave = try XCTUnwrap(choice.waveData(), "\(choice)")
            XCTAssertTrue(seen.insert(wave).inserted, "Duplicate waveform for \(choice)")
            let expectedFrames = choice.frameCount
            func u16(_ i: Int) -> UInt16 { UInt16(wave[i]) | (UInt16(wave[i + 1]) << 8) }
            func u32(_ i: Int) -> UInt32 { UInt32(u16(i)) | (UInt32(u16(i + 2)) << 16) }
            XCTAssertEqual(String(decoding: wave[0..<4], as: UTF8.self), "RIFF")
            XCTAssertEqual(String(decoding: wave[8..<16], as: UTF8.self), "WAVEfmt ")
            XCTAssertEqual(String(decoding: wave[36..<40], as: UTF8.self), "data")
            XCTAssertEqual(u32(4), UInt32(wave.count - 8))
            XCTAssertEqual(u16(20), 1)
            XCTAssertEqual(u16(22), 1)
            XCTAssertEqual(u32(24), 24_000)
            XCTAssertEqual(u16(34), 16)
            XCTAssertEqual(u32(40), UInt32(expectedFrames * 2))
            let pcm = stride(from: 44, to: wave.count, by: 2).map { Int(Int16(bitPattern: u16($0))) }
            XCTAssertEqual(pcm.count, expectedFrames)
            XCTAssertEqual(pcm.first, 0, "\(choice) must start at zero")
            XCTAssertEqual(pcm.last, 0, "\(choice) must end at zero")
            XCTAssertGreaterThan(pcm.max() ?? 0, 1_000, "\(choice) should be audible")
            XCTAssertLessThanOrEqual(pcm.map(abs).max() ?? 0, 6_000, "\(choice) must stay quiet")
        }
    }
}
