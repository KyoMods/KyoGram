import AVFoundation
import ConvertOpusToAAC
import Foundation
import SwiftSignalKit
import XCTest

final class KyoVoiceConversionTests: XCTestCase {
    // 120 ms generated sinusoid (690 Hz, mono Opus), not a voice recording.
    private let fixture = "T2dnUwACAAAAAAAAAACik/K+AAAAALtOZUwBE09wdXNIZWFkAQE4AYC7AAAAAABPZ2dTAAAAAAAAAAAAAKKT8r4BAAAAzvuu0gE9T3B1c1RhZ3MMAAAATGF2ZjYxLjcuMTAzAQAAAB0AAABlbmNvZGVyPUxhdmM2MS4xOS4xMDEgbGlib3B1c09nZ1MABLgXAAAAAAAAopPyvgIAAABjca2OBzIuFRwgGxRIgohAZnBbVd3u+jAE0wcCMEMTS+pMshiymPBKw449QV29O8zvwT3XNWJZEnUhwPb2gEikiFeajE0kRkOhKs5frrQNS5ci+GPXErm83jl7j0EyZO6Z6ITXRZZAIFCK0fxInBud74ggYtun1rMsk+w4jOoIIkhIm6NS8wuf6ZtpPlrIdM+d02PqhyzNcV1i/F0YSJujXe+IIGLbqHy82jhIBZNE0fhc2oCoECL4XeSDIC5Im6Nd74eJAP5YumIuxaIGieRGMksc5GqPU4BIBmrmhANwCCkXFayBMVbd5akpnA=="

    private func withFixture(_ data: Data, body: (URL, URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("source.ogg")
        try data.write(to: source)
        try body(source, directory.appendingPathComponent("result.m4a"))
    }

    private func assertConversion(source: URL, output: URL, expectedPath: String?, file: StaticString = #filePath, line: UInt = #line) {
        let value = expectation(description: "one path result")
        value.assertForOverFulfill = true
        let completion = expectation(description: "conversion completed")
        completion.assertForOverFulfill = true
        let disposable = convertOpusToAAC(sourcePath: source.path, allocateTempFile: { output.path }).start(
            next: {
                XCTAssertEqual($0, expectedPath, file: file, line: line)
                value.fulfill()
            },
            completed: { completion.fulfill() }
        )
        defer { disposable.dispose() }
        wait(for: [value, completion], timeout: 10.0, enforceOrder: true)
    }

    func testRealOpusConversionReturnsAReadableAACFile() throws {
        try withFixture(try XCTUnwrap(Data(base64Encoded: fixture))) { source, output in
            assertConversion(source: source, output: output, expectedPath: output.path)
            let audio = try AVAudioFile(forReading: output)
            XCTAssertEqual(audio.fileFormat.streamDescription.pointee.mFormatID, kAudioFormatMPEG4AAC)
            XCTAssertGreaterThan(audio.length, 0)
            XCTAssertEqual(audio.fileFormat.channelCount, 1)
        }
    }

    func testCorruptOpusCompletesWithoutHandingOffAPartialFile() throws {
        try withFixture(Data("not an audio stream".utf8)) { source, output in
            assertConversion(source: source, output: output, expectedPath: nil)
            XCTAssertFalse(FileManager.default.fileExists(atPath: output.path))
        }
    }

    func testExistingOutputIsNotReplacedOrReturnedAsSuccessfulConversion() throws {
        try withFixture(try XCTUnwrap(Data(base64Encoded: fixture))) { source, output in
            let existing = Data("existing file".utf8)
            try existing.write(to: output)
            assertConversion(source: source, output: output, expectedPath: nil)
            XCTAssertEqual(try Data(contentsOf: output), existing)
        }
    }
}
