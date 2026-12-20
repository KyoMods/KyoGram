import AVFoundation
import Foundation
import Speech
import SwiftSignalKit

public enum AppleAudioTranscriptionFailure: Error {
    case permissionDenied, restricted, unsupportedLanguage(String), temporarilyUnavailable
    case audioUnavailable, invalidAudio, noSpeech, recognitionFailed
}

public typealias AppleAudioTranscriptionResult = Result<String, AppleAudioTranscriptionFailure>

// The caller owns a converted .m4a for the entire subscription. Never copy or upload it.
public func transcribeAudio(path: String, appLocale: String, baseLocale: String) -> Signal<AppleAudioTranscriptionResult, NoError> {
    return Signal { subscriber in
        let queue = Queue(name: "org.kyogram.speech.file")
        // All mutable state, including authorization callbacks and disposal, is serialized here.
        var finished = false
        var task: SFSpeechRecognitionTask?
        func finish(_ result: AppleAudioTranscriptionResult) {
            guard !finished else { return }
            finished = true
            task?.cancel()
            task = nil
            subscriber.putNext(result)
            subscriber.putCompletion()
        }
        func authorized(_ status: SFSpeechRecognizerAuthorizationStatus) {
            guard !finished else { return }
            switch status {
            case .authorized: break
            case .denied: finish(.failure(.permissionDenied)); return
            case .restricted: finish(.failure(.restricted)); return
            case .notDetermined: finish(.failure(.recognitionFailed)); return
            @unknown default: finish(.failure(.recognitionFailed)); return
            }
            let requestedLanguage = appLocale.isEmpty ? (baseLocale.isEmpty ? Locale.current.identifier : baseLocale) : appLocale
            guard #available(iOS 13.0, *) else {
                finish(.failure(.unsupportedLanguage(requestedLanguage)))
                return
            }
            let selection = AppleSpeechLanguage.resolve(
                requested: requestedLanguage,
                base: baseLocale,
                preferred: Locale.preferredLanguages + [Locale.current.identifier],
                supported: SFSpeechRecognizer.supportedLocales().map(\.identifier)
            )
            var hasLocalRecognizer = false
            var selected: SFSpeechRecognizer?
            for identifier in selection.candidates {
                guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: identifier)),
                      AppleSpeechLanguage.sameLocale(recognizer.locale.identifier, identifier), recognizer.supportsOnDeviceRecognition else { continue }
                hasLocalRecognizer = true
                if recognizer.isAvailable {
                    selected = recognizer
                    break
                }
            }
            guard let recognizer = selected else {
                finish(.failure(hasLocalRecognizer ? .temporarilyUnavailable : .unsupportedLanguage(selection.language)))
                return
            }
            let request = SFSpeechURLRecognitionRequest(url: URL(fileURLWithPath: path))
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = false
            if #available(iOS 16.0, *) { request.addsPunctuation = true }
            task = recognizer.recognitionTask(with: request) { result, error in
                queue.justDispatch {
                    if let result, result.isFinal {
                        let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                        finish(text.isEmpty ? .failure(.noSpeech) : .success(text))
                    } else if error != nil {
                        // Do not infer the cause (or keyboard dictation state) from a private OS error code.
                        finish(.failure(.recognitionFailed))
                    }
                }
            }
        }
        queue.async {
            guard FileManager.default.isReadableFile(atPath: path),
                  let audio = try? AVAudioFile(forReading: URL(fileURLWithPath: path)), audio.length > 0 else {
                finish(.failure(.invalidAudio))
                return
            }
            let status = SFSpeechRecognizer.authorizationStatus()
            if status == .notDetermined {
                SFSpeechRecognizer.requestAuthorization { status in queue.async { authorized(status) } }
            } else {
                authorized(status)
            }
        }
        return ActionDisposable {
            queue.async {
                finished = true
                task?.cancel()
                task = nil
            }
        }
    }
}
