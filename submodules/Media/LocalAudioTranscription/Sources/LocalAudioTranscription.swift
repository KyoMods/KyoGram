import Foundation
import SwiftSignalKit
import Speech

private struct TranscriptionResult {
    var text: String
    var confidence: Float
    var isFinal: Bool
}

// ASTROGRAM: Configure Apple speech recognition off the UI thread.
private func transcribeAudio(path: String, locale: String) -> Signal<TranscriptionResult?, NoError> {
    return Signal { subscriber in
        let disposable = MetaDisposable()
        SFSpeechRecognizer.requestAuthorization { status in
            Queue.concurrentDefaultQueue().async {
                guard status == .authorized else {
                    print("AstroGram Speech: authorization unavailable (\(status.rawValue))")
                    subscriber.putNext(nil)
                    subscriber.putCompletion()
                    return
                }
                guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)), recognizer.isAvailable else {
                    print("AstroGram Speech: recognizer unavailable for locale \(locale)")
                    subscriber.putNext(nil)
                    subscriber.putCompletion()
                    return
                }

                // ASTROGRAM: Prefer Apple's network service when the device model is broken.
                recognizer.supportsOnDeviceRecognition = false

                let temporaryURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString + ".m4a")
                do {
                    try FileManager.default.copyItem(at: URL(fileURLWithPath: path), to: temporaryURL)
                } catch {
                    subscriber.putNext(nil)
                    subscriber.putCompletion()
                    return
                }
                let request = SFSpeechURLRecognitionRequest(url: temporaryURL)
                // ASTROGRAM: Allow Apple's service when on-device recognition is unavailable.
                request.requiresOnDeviceRecognition = false
                request.shouldReportPartialResults = false
                if #available(iOS 16.0, *) {
                    request.addsPunctuation = true
                }
                let task = recognizer.recognitionTask(with: request) { result, error in
                    if let result = result {
                        let segments = result.bestTranscription.segments
                        let confidence = segments.isEmpty ? 0.0 : segments.reduce(Float(0.0), { $0 + $1.confidence }) / Float(segments.count)
                        subscriber.putNext(TranscriptionResult(text: result.bestTranscription.formattedString, confidence: confidence, isFinal: result.isFinal))
                        if result.isFinal {
                            subscriber.putCompletion()
                        }
                    } else if let error = error as NSError? {
                        print("AstroGram Speech: recognition failed (\(error.domain), \(error.code)) for locale \(locale)")
                        subscriber.putNext(nil)
                        subscriber.putCompletion()
                    }
                }
                disposable.set(ActionDisposable {
                    task.cancel()
                    try? FileManager.default.removeItem(at: temporaryURL)
                })
            }
        }
        return disposable
    }
}

public struct LocallyTranscribedAudio {
    public var text: String
    public var isFinal: Bool
}

public func transcribeAudio(path: String, appLocale: String) -> Signal<LocallyTranscribedAudio?, NoError> {
    var signals: [Signal<TranscriptionResult?, NoError>] = []
    // ASTROGRAM: Match recognition language to Telegram's selected language.
    let locales = [appLocale.isEmpty ? Locale.current.identifier : appLocale]
    for locale in locales {
        signals.append(transcribeAudio(path: path, locale: locale))
    }
    var resultSignal: Signal<[TranscriptionResult?], NoError> = .single([])
    for signal in signals {
        resultSignal = resultSignal |> mapToSignal { result -> Signal<[TranscriptionResult?], NoError> in
            return signal |> map { next in
                return result + [next]
            }
        }
    }
    
    return resultSignal
    |> map { results -> LocallyTranscribedAudio? in
        let sortedResults = results.compactMap({ $0 }).sorted(by: { lhs, rhs in
            return lhs.confidence > rhs.confidence
        })
        return sortedResults.first.flatMap { result -> LocallyTranscribedAudio in
            return LocallyTranscribedAudio(text: result.text, isFinal: result.isFinal)
        }
    }
}
