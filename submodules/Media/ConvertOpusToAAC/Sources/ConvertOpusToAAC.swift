import Foundation
import UniversalMediaPlayer
import AVFoundation
import SwiftSignalKit

// AVFoundation's sendable callbacks retain this job but use its private serial queue.
// Cancellation is the only cross-queue mutation; Atomic serializes it.
private final class OpusAACConversion: @unchecked Sendable {
    private let queue = Queue()
    private let isCancelled = Atomic(value: false)
    private let sourcePath: String
    private let allocateTempFile: () -> String
    private let subscriber: Subscriber<String?, NoError>
    private var wroteSamples = false
    private var finishedInput = false

    init(sourcePath: String, allocateTempFile: @escaping () -> String, subscriber: Subscriber<String?, NoError>) {
        self.sourcePath = sourcePath
        self.allocateTempFile = allocateTempFile
        self.subscriber = subscriber
    }

    func start() {
        self.queue.async {
            guard !self.isCancelled.with({ $0 }) else { return }
            do {
                try self.startWriting()
            } catch {
                self.emit(nil)
            }
        }
    }

    func cancel() {
        _ = self.isCancelled.swap(true)
    }

    private func emit(_ path: String?) {
        self.subscriber.putNext(path)
        self.subscriber.putCompletion()
    }

    private func startWriting() throws {
        let audioSource = SoftwareAudioSource(path: self.sourcePath)
        let outputPath = self.allocateTempFile()
        let writer = try AVAssetWriter(outputURL: URL(fileURLWithPath: outputPath), fileType: .m4a)

        var channelLayout = AudioChannelLayout()
        memset(&channelLayout, 0, MemoryLayout<AudioChannelLayout>.size)
        channelLayout.mChannelLayoutTag = kAudioChannelLayoutTag_Mono

        let outputSettings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 48000,
            AVEncoderBitRateKey: 32000,
            AVNumberOfChannelsKey: 1,
            AVChannelLayoutKey: NSData(bytes: &channelLayout, length: MemoryLayout<AudioChannelLayout>.size)
        ]

        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: outputSettings)
        guard writer.canAdd(input) else {
            self.emit(nil)
            return
        }
        writer.add(input)
        guard writer.startWriting() else {
            self.emit(nil)
            return
        }
        writer.startSession(atSourceTime: .zero)

        // @Sendable callbacks must not capture mutable local input state.
        self.queueDrain(input: input, writer: writer, source: audioSource, outputPath: outputPath)
    }

    private func queueDrain(input: AVAssetWriterInput, writer: AVAssetWriter, source: SoftwareAudioSource, outputPath: String) {
        // This reference crosses only between callbacks on the same queue.
        let drain = Drain(input: input, writer: writer, source: source, outputPath: outputPath)
        input.requestMediaDataWhenReady(on: self.queue.queue) {
            self.drain(drain)
        }
    }

    private final class Drain: @unchecked Sendable {
        let input: AVAssetWriterInput
        let writer: AVAssetWriter
        let source: SoftwareAudioSource
        let outputPath: String

        init(input: AVAssetWriterInput, writer: AVAssetWriter, source: SoftwareAudioSource, outputPath: String) {
            self.input = input
            self.writer = writer
            self.source = source
            self.outputPath = outputPath
        }
    }

    private func stopWriting(_ writer: AVAssetWriter) {
        self.finishedInput = true
        if writer.status == .writing {
            writer.cancelWriting()
        }
        self.emit(nil)
    }

    private func drain(_ drain: Drain) {
        while !self.finishedInput {
            if self.isCancelled.with({ $0 }) || drain.writer.status != .writing {
                self.stopWriting(drain.writer)
                return
            }
            guard drain.input.isReadyForMoreMediaData else { return }
            if let sampleBuffer = drain.source.readSampleBuffer() {
                guard drain.input.append(sampleBuffer) else {
                    self.stopWriting(drain.writer)
                    return
                }
                self.wroteSamples = true
            } else if self.wroteSamples {
                self.finishedInput = true
                drain.input.markAsFinished()
                drain.writer.finishWriting {
                    self.queue.justDispatch {
                        self.emit(drain.writer.status == .completed ? drain.outputPath : nil)
                    }
                }
            } else {
                self.stopWriting(drain.writer)
            }
        }
    }
}

public func convertOpusToAAC(sourcePath: String, allocateTempFile: @escaping () -> String) -> Signal<String?, NoError> {
    return Signal { subscriber in
        let conversion = OpusAACConversion(sourcePath: sourcePath, allocateTempFile: allocateTempFile, subscriber: subscriber)
        conversion.start()
        return ActionDisposable { conversion.cancel() }
    }
}
