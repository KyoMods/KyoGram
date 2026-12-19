import Foundation
import UIKit
import AVFoundation
import PhotosUI
import UniformTypeIdentifiers
import Postbox
import Display
import AccountContext
import ChatPresentationInterfaceState
import TelegramCore
import SwiftSignalKit
import AstroSettings

private enum AstroRoundImportError: Error {
    case unsupported
}

private final class AstroRoundImportFile {
    let file: EngineTempBox.File
    var url: URL { URL(fileURLWithPath: self.file.path) }

    init(fileExtension: String) {
        self.file = EngineTempBox.shared.tempFile(fileName: "video." + fileExtension)
    }

    deinit {
        EngineTempBox.shared.dispose(self.file)
    }
}

@available(iOS 15.0, *)
private final class AstroRoundPhotoPickerDelegate: NSObject, PHPickerViewControllerDelegate {
    let completion: (UIViewController, NSItemProvider?) -> Void

    init(completion: @escaping (UIViewController, NSItemProvider?) -> Void) {
        self.completion = completion
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        self.completion(picker, results.first?.itemProvider)
    }
}

@available(iOS 15.0, *)
private final class AstroRoundSource {
    let file: AstroRoundImportFile
    let asset: AVURLAsset
    let videoTrack: AVAssetTrack
    let audioTracks: [AVAssetTrack]
    let startTime: CMTime
    let duration: Double
    let transform: CGAffineTransform
    let orientedRect: CGRect

    init(file: AstroRoundImportFile, asset: AVURLAsset, videoTrack: AVAssetTrack, audioTracks: [AVAssetTrack], startTime: CMTime, duration: Double, transform: CGAffineTransform, orientedRect: CGRect) {
        self.file = file
        self.asset = asset
        self.videoTrack = videoTrack
        self.audioTracks = audioTracks
        self.startTime = startTime
        self.duration = duration
        self.transform = transform
        self.orientedRect = orientedRect
    }

    static func load(file: AstroRoundImportFile) async throws -> AstroRoundSource {
        let asset = AVURLAsset(url: file.url)
        guard try await asset.load(.isPlayable), try await asset.load(.hasProtectedContent) == false,
              let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw AstroRoundImportError.unsupported
        }
        let trackRange = try await track.load(.timeRange)
        let assetDuration = try await asset.load(.duration)
        let start = CMTimeMaximum(.zero, trackRange.start)
        let end = CMTimeMinimum(CMTimeRangeGetEnd(trackRange), assetDuration)
        let duration = CMTimeSubtract(end, start).seconds
        let naturalSize = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let rect = CGRect(origin: .zero, size: naturalSize).applying(transform).standardized
        guard duration.isFinite, duration >= 0.25, duration <= 600.0,
              rect.origin.x.isFinite, rect.origin.y.isFinite,
              AstroRoundImportGeometry.filledFrame(source: rect.size, side: 400.0, x: 0, y: 0) != nil else {
            throw AstroRoundImportError.unsupported
        }
        return AstroRoundSource(file: file, asset: asset, videoTrack: track, audioTracks: try await asset.loadTracks(withMediaType: .audio), startTime: start, duration: duration, transform: transform, orientedRect: rect)
    }
}

@available(iOS 15.0, *)
private struct AstroRoundResult {
    let data: Data
    let thumbnail: Data
    let duration: Double
}

@available(iOS 15.0, *)
private final class AstroRoundImportEditor: UIViewController {
    private let isRussian: Bool
    private let accountCanExport: Signal<Bool, NoError>
    private let completion: (AstroRoundImportEditor, AstroRoundResult) -> Bool
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let preview = UIView()
    private let start = UISlider()
    private let end = UISlider()
    private let horizontal = UISlider()
    private let vertical = UISlider()
    private let durationLabel = UILabel()
    private let status = UILabel()
    private let playButton = UIButton(type: .system)
    private let sendButton = UIButton(type: .system)
    private let player = AVPlayer()
    private let playerLayer = AVPlayerLayer()
    private let activeAccount = Atomic(false)
    private var accountObserver: Disposable?
    private var invalidated = false
    private var providerProgress: Progress?
    private var prepareTask: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    private var source: AstroRoundSource?
    private var selection: Range<Double> = 0.0 ..< 0.0

    init(isRussian: Bool, accountCanExport: Signal<Bool, NoError>, completion: @escaping (AstroRoundImportEditor, AstroRoundResult) -> Bool) {
        self.isRussian = isRussian
        self.accountCanExport = accountCanExport
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { return nil }

    deinit {
        self.accountObserver?.dispose()
        self.providerProgress?.cancel()
        self.prepareTask?.cancel()
        self.exportTask?.cancel()
    }

    private func local(_ english: String, _ russian: String) -> String {
        self.isRussian ? russian : english
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = self.local("Video Message", "Видеосообщение")
        self.view.backgroundColor = .systemBackground
        self.navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(self.cancel))
        self.view.addSubview(self.scroll)
        self.scroll.translatesAutoresizingMaskIntoConstraints = false
        self.scroll.addSubview(self.stack)
        self.stack.translatesAutoresizingMaskIntoConstraints = false
        self.stack.axis = .vertical
        self.stack.spacing = 12.0
        let layout = self.view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            self.scroll.topAnchor.constraint(equalTo: layout.topAnchor),
            self.scroll.bottomAnchor.constraint(equalTo: layout.bottomAnchor),
            self.scroll.leadingAnchor.constraint(equalTo: layout.leadingAnchor),
            self.scroll.trailingAnchor.constraint(equalTo: layout.trailingAnchor),
            self.stack.topAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.topAnchor, constant: 16.0),
            self.stack.bottomAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.bottomAnchor, constant: -16.0),
            self.stack.leadingAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.leadingAnchor, constant: 20.0),
            self.stack.trailingAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.trailingAnchor, constant: -20.0),
            self.stack.widthAnchor.constraint(equalTo: self.scroll.frameLayoutGuide.widthAnchor, constant: -40.0)
        ])
        self.preview.backgroundColor = .black
        self.preview.clipsToBounds = true
        self.preview.layer.addSublayer(self.playerLayer)
        self.playerLayer.player = self.player
        self.playerLayer.videoGravity = .resize
        self.player.allowsExternalPlayback = false
        let previewContainer = UIView()
        previewContainer.addSubview(self.preview)
        self.preview.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            self.preview.widthAnchor.constraint(equalTo: self.preview.heightAnchor),
            self.preview.heightAnchor.constraint(equalToConstant: 200.0),
            self.preview.centerXAnchor.constraint(equalTo: previewContainer.centerXAnchor),
            self.preview.topAnchor.constraint(equalTo: previewContainer.topAnchor),
            self.preview.bottomAnchor.constraint(equalTo: previewContainer.bottomAnchor)
        ])
        self.stack.addArrangedSubview(previewContainer)
        self.addButton(self.playButton, title: self.local("Play from start", "Воспроизвести с начала"), action: #selector(self.play))
        self.durationLabel.textAlignment = .center
        self.durationLabel.font = .preferredFont(forTextStyle: .subheadline)
        self.stack.addArrangedSubview(self.durationLabel)
        self.addSlider(self.start, title: self.local("Trim start", "Начало"), action: #selector(self.updateTrim(_:)))
        self.addSlider(self.end, title: self.local("Trim end", "Конец"), action: #selector(self.updateTrim(_:)))
        self.addSlider(self.horizontal, title: self.local("Horizontal crop", "Кадр по горизонтали"), action: #selector(self.updateCrop))
        self.addSlider(self.vertical, title: self.local("Vertical crop", "Кадр по вертикали"), action: #selector(self.updateCrop))
        self.horizontal.minimumValue = -1.0
        self.horizontal.maximumValue = 1.0
        self.vertical.minimumValue = -1.0
        self.vertical.maximumValue = 1.0
        self.addButton(self.sendButton, title: self.local("Send Video Message", "Отправить кружок"), action: #selector(self.send))
        self.status.textAlignment = .center
        self.status.numberOfLines = 0
        self.status.text = self.local("Reading the selected clip…", "Открываю выбранное видео…")
        self.stack.addArrangedSubview(self.status)
        self.setEditingEnabled(false)
        let activeAccount = self.activeAccount
        self.accountObserver = self.accountCanExport.start(next: { [weak self] canExport in
            let _ = activeAccount.swap(canExport)
            if !canExport {
                DispatchQueue.main.async { [weak self] in self?.cancel() }
            }
        })
    }

    var hasActivePresentation: Bool {
        guard !self.invalidated, self.activeAccount.with({ $0 }),
              let navigation = self.navigationController, navigation.topViewController === self,
              let root = self.viewIfLoaded?.window?.rootViewController,
              root.presentedViewController === navigation, !navigation.isBeingDismissed,
              self.presentedViewController == nil, UIApplication.shared.applicationState == .active else { return false }
        return true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        self.player.pause()
        if self.isBeingDismissed || self.navigationController?.isBeingDismissed == true {
            self.invalidate()
        }
    }

    private func addButton(_ button: UIButton, title: String, action: Selector) {
        button.setTitle(title, for: .normal)
        button.addTarget(self, action: action, for: .touchUpInside)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44.0).isActive = true
        self.stack.addArrangedSubview(button)
    }

    private func addSlider(_ slider: UISlider, title: String, action: Selector) {
        let label = UILabel()
        label.text = title
        label.font = .preferredFont(forTextStyle: .subheadline)
        slider.accessibilityLabel = title
        slider.addTarget(self, action: action, for: .valueChanged)
        self.stack.addArrangedSubview(label)
        self.stack.addArrangedSubview(slider)
    }

    func load(from provider: NSItemProvider) {
        self.loadViewIfNeeded()
        guard !self.invalidated else { return }
        guard provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) else {
            self.displayReadFailure()
            return
        }
        self.providerProgress = provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier, completionHandler: { [weak self] url, _ in
            let file: AstroRoundImportFile?
            do {
                guard let url, url.isFileURL else { throw AstroRoundImportError.unsupported }
                let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize, size > 0, size <= 250_000_000 else {
                    throw AstroRoundImportError.unsupported
                }
                let ext = ["mov", "mp4", "m4v"].contains(url.pathExtension.lowercased()) ? url.pathExtension.lowercased() : "mov"
                let temp = AstroRoundImportFile(fileExtension: ext)
                try FileManager.default.copyItem(at: url, to: temp.url)
                file = temp
            } catch {
                file = nil
            }
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.invalidated, self.viewIfLoaded?.window != nil else { return }
                self.providerProgress = nil
                guard let file else {
                    self.displayReadFailure()
                    return
                }
                self.prepareTask = Task { @MainActor [weak self] in
                    guard let source = try? await AstroRoundSource.load(file: file), !Task.isCancelled else {
                        if !Task.isCancelled { self?.displayReadFailure() }
                        return
                    }
                    guard let self, !self.invalidated else { return }
                    self.source = source
                    self.start.maximumValue = Float(source.duration)
                    self.end.maximumValue = Float(source.duration)
                    self.selection = 0.0 ..< min(60.0, source.duration)
                    self.player.replaceCurrentItem(with: AVPlayerItem(asset: source.asset))
                    self.updateSelection(seekTo: self.selection.lowerBound)
                    self.setEditingEnabled(true)
                    self.updateCrop()
                    self.status.text = nil
                }
            }
        })
    }

    private func displayReadFailure() {
        self.status.text = self.local("This clip can’t be opened. Choose an unprotected movie up to 10 minutes and 250 MB.", "Не удалось открыть клип. Выбери видео без защиты, не длиннее 10 минут и не больше 250 МБ.")
    }

    private func setEditingEnabled(_ enabled: Bool) {
        self.start.isEnabled = enabled
        self.end.isEnabled = enabled
        self.horizontal.isEnabled = enabled && (self.source?.orientedRect.width ?? 0) > (self.source?.orientedRect.height ?? 0)
        self.vertical.isEnabled = enabled && (self.source?.orientedRect.height ?? 0) > (self.source?.orientedRect.width ?? 0)
        self.playButton.isEnabled = enabled
        self.sendButton.isEnabled = enabled
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        self.preview.layer.cornerRadius = self.preview.bounds.width / 2.0
        self.updateCrop()
    }

    @objc private func updateCrop() {
        guard let source = self.source,
              let frame = AstroRoundImportGeometry.filledFrame(source: source.orientedRect.size, side: self.preview.bounds.width, x: CGFloat(self.horizontal.value), y: CGFloat(self.vertical.value)) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.playerLayer.frame = frame
        CATransaction.commit()
    }

    @objc private func updateTrim(_ sender: UISlider) {
        guard let source = self.source,
              let selection = AstroRoundImportGeometry.trim(start: Double(self.start.value), end: Double(self.end.value), duration: source.duration, changingStart: sender === self.start) else { return }
        self.player.pause()
        self.selection = selection
        self.updateSelection(seekTo: sender === self.start ? selection.lowerBound : max(selection.lowerBound, selection.upperBound - 1.0 / 30.0))
    }

    private func time(_ seconds: Double) -> CMTime {
        CMTimeAdd(self.source?.startTime ?? .zero, CMTime(seconds: seconds, preferredTimescale: 60_000))
    }

    private func updateSelection(seekTo seconds: Double) {
        self.start.value = Float(self.selection.lowerBound)
        self.end.value = Float(self.selection.upperBound)
        self.durationLabel.text = String(format: "%.1fs – %.1fs", self.selection.lowerBound, self.selection.upperBound)
        self.player.currentItem?.forwardPlaybackEndTime = self.time(self.selection.upperBound)
        self.player.seek(to: self.time(seconds), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    @objc private func play() {
        self.updateSelection(seekTo: self.selection.lowerBound)
        self.player.play()
    }

    private func invalidate() {
        self.invalidated = true
        self.providerProgress?.cancel()
        self.prepareTask?.cancel()
        self.exportTask?.cancel()
        self.player.pause()
        self.player.replaceCurrentItem(with: nil)
        self.source = nil
    }

    @objc private func cancel() {
        guard !self.invalidated else { return }
        self.invalidate()
        self.dismiss(animated: true)
    }

    @objc private func send() {
        guard !self.invalidated, let source = self.source else { return }
        self.player.pause()
        self.setEditingEnabled(false)
        self.status.text = self.local("Preparing the video message…", "Готовлю кружок…")
        let timeRange = CMTimeRange(start: self.time(self.selection.lowerBound), end: self.time(self.selection.upperBound))
        let x = CGFloat(self.horizontal.value)
        let y = CGFloat(self.vertical.value)
        self.exportTask = Task { @MainActor [weak self] in
            do {
                let result = try await Self.export(source: source, range: timeRange, x: x, y: y)
                try Task.checkCancellation()
                guard let self, self.hasActivePresentation else { return }
                if self.completion(self, result) {
                    self.dismiss(animated: true)
                } else {
                    self.status.text = self.local("Video messages are no longer available in this chat.", "В этом чате больше нельзя отправить кружок.")
                }
            } catch is CancellationError {
            } catch {
                if let self, !self.invalidated, !Task.isCancelled {
                    self.setEditingEnabled(true)
                    self.status.text = self.local("The clip could not be exported.", "Не удалось экспортировать клип.")
                }
            }
        }
    }

    private static func export(source: AstroRoundSource, range: CMTimeRange, x: CGFloat, y: CGFloat) async throws -> AstroRoundResult {
        let side: CGFloat = 400.0
        let composition = AVMutableComposition()
        guard let frame = AstroRoundImportGeometry.filledFrame(source: source.orientedRect.size, side: side, x: x, y: y),
              let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw AstroRoundImportError.unsupported
        }
        try videoTrack.insertTimeRange(range, of: source.videoTrack, at: .zero)
        if let sourceAudio = source.audioTracks.first {
            let audioRange = CMTimeRangeGetIntersection(range, try await sourceAudio.load(.timeRange))
            if audioRange.duration > .zero {
                guard let audio = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                    throw AstroRoundImportError.unsupported
                }
                try audio.insertTimeRange(audioRange, of: sourceAudio, at: CMTimeSubtract(audioRange.start, range.start))
            }
        }
        let scale = side / min(source.orientedRect.width, source.orientedRect.height)
        let transform = source.transform
            .concatenating(CGAffineTransform(translationX: -source.orientedRect.minX, y: -source.orientedRect.minY))
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: frame.minX, y: frame.minY))
        let videoComposition: AVVideoComposition
        let compositionRange = CMTimeRange(start: .zero, duration: range.duration)
        let size = CGSize(width: side, height: side)
        if #available(iOS 26.0, *) {
            var layer = AVVideoCompositionLayerInstruction.Configuration(trackID: videoTrack.trackID)
            layer.setTransform(transform, at: .zero)
            let instruction = AVVideoCompositionInstruction(configuration: .init(layerInstructions: [.init(configuration: layer)], timeRange: compositionRange))
            videoComposition = AVVideoComposition(configuration: .init(frameDuration: CMTime(value: 1, timescale: 30), instructions: [instruction], renderSize: size))
        } else {
            videoComposition = self.legacyComposition(track: videoTrack, range: compositionRange, size: size, transform: transform)
        }
        let file = AstroRoundImportFile(fileExtension: "mp4")
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality), exporter.supportedFileTypes.contains(.mp4) else {
            throw AstroRoundImportError.unsupported
        }
        exporter.videoComposition = videoComposition
        exporter.metadata = []
        exporter.shouldOptimizeForNetworkUse = true
        try Task.checkCancellation()
        // The current SDK back-deploys this async export; task cancellation also cancels the export.
        try await exporter.export(to: file.url, as: .mp4)
        try Task.checkCancellation()
        let thumbnailAsset = AVURLAsset(url: file.url)
        let actualDuration = try await thumbnailAsset.load(.duration).seconds
        guard actualDuration.isFinite, actualDuration > 0.0, actualDuration <= 60.05,
              let size = try file.url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0,
              size <= 24_000_000 else { throw AstroRoundImportError.unsupported }
        let generator = AVAssetImageGenerator(asset: thumbnailAsset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 320, height: 320)
        let image = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CGImage, Error>) in
            generator.generateCGImagesAsynchronously(forTimes: [NSValue(time: .zero)]) { _, image, _, _, error in
                if let image { continuation.resume(returning: image) }
                else { continuation.resume(throwing: error ?? AstroRoundImportError.unsupported) }
            }
        }
        guard let thumbnail = UIImage(cgImage: image).jpegData(compressionQuality: 0.65) else { throw AstroRoundImportError.unsupported }
        let data = try Data(contentsOf: file.url)
        return AstroRoundResult(data: data, thumbnail: thumbnail, duration: actualDuration)
    }

    @available(iOS, introduced: 15.0, deprecated: 26.0)
    private static func legacyComposition(track: AVCompositionTrack, range: CMTimeRange, size: CGSize, transform: CGAffineTransform) -> AVVideoComposition {
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(transform, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = range
        instruction.layerInstructions = [layer]
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = size
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.instructions = [instruction]
        return videoComposition
    }

}

extension ChatControllerImpl {
    var astroCanImportRoundVideo: Bool {
        let state = self.presentationInterfaceState
        guard let peer = state.renderedPeer?.peer, let peerId = self.chatLocation.peerId,
              peerId.namespace != Namespaces.Peer.SecretChat, !state.peerIsBlocked, !state.isNotAccessible,
              state.slowmodeState == nil, state.sendPaidMessageStars == nil, !state.isPremiumRequiredForMessaging,
              state.editMessageState == nil, state.voiceMessagesAvailable, state.isGeneralThreadClosed != true,
              state.interfaceState.postSuggestionState == nil, !state.copyProtectionEnabled, !state.myCopyProtectionEnabled,
              canSendMessagesToChat(state), self.audioRecorderValue == nil, self.videoRecorderValue == nil else { return false }
        switch state.subject {
        case nil, .message?: break
        default: return false
        }
        if let channel = peer as? TelegramChannel {
            return channel.hasBannedPermission(.banSendInstantVideos) == nil && channel.hasBannedPermission(.banSendVideos) == nil
        } else if let group = peer as? TelegramGroup {
            return !group.hasBannedPermission(.banSendInstantVideos) && !group.hasBannedPermission(.banSendVideos)
        }
        return peer is TelegramUser
    }

    @available(iOS 15.0, *)
    func astroPresentRoundVideoPicker() {
        guard self.astroCanImportRoundVideo, self.astroRoundVideoPickerDelegate == nil,
              let root = self.viewIfLoaded?.window?.rootViewController, root.presentedViewController == nil,
              let peerId = self.chatLocation.peerId else { return }
        let chatLocation = self.chatLocation
        let reply = self.presentationInterfaceState.interfaceState.replyMessageSubject?.subjectModel
        let isRussian = self.presentationData.strings.baseLanguageCode.hasPrefix("ru")
        let delegate = AstroRoundPhotoPickerDelegate(completion: { [weak self, weak root] picker, provider in
            picker.dismiss(animated: true, completion: { [weak self, weak root] in
                guard let self else { return }
                self.astroRoundVideoPickerDelegate = nil
                guard let provider, let root, self.astroCanImportRoundVideo, self.chatLocation == chatLocation,
                      self.viewIfLoaded?.window?.rootViewController === root, root.presentedViewController == nil else { return }
                let shared = self.context.sharedContext
                let accountId = self.context.account.id
                let accountCanExport = combineLatest(shared.activeAccountContexts, shared.appLockContext.isPasscodeLocked, shared.applicationBindings.applicationIsActive)
                |> map { accounts, isLocked, isActive in
                    accounts.primary?.account.id == accountId && !isLocked && isActive
                }
                let editor = AstroRoundImportEditor(isRussian: isRussian, accountCanExport: accountCanExport, completion: { [weak self, weak root] editor, result in
                    guard let self, let root, editor.hasActivePresentation,
                          self.viewIfLoaded?.window?.rootViewController === root,
                          self.chatLocation == chatLocation, self.chatLocation.peerId == peerId,
                          self.astroCanImportRoundVideo else { return false }
                    let resource = LocalFileMediaResource(fileId: Int64.random(in: Int64.min ... Int64.max), size: Int64(result.data.count))
                    let thumbnail = LocalFileMediaResource(fileId: Int64.random(in: Int64.min ... Int64.max))
                    self.context.engine.resources.storeResourceData(id: EngineMediaResource.Id(resource.id), data: result.data, synchronous: true)
                    self.context.engine.resources.storeResourceData(id: EngineMediaResource.Id(thumbnail.id), data: result.thumbnail)
                    let previews = [TelegramMediaImageRepresentation(dimensions: PixelDimensions(width: 320, height: 320), resource: thumbnail, progressiveSizes: [], immediateThumbnailData: nil, hasVideo: false, isPersonal: false)]
                    let file = TelegramMediaFile(fileId: EngineMedia.Id(namespace: Namespaces.Media.LocalFile, id: Int64.random(in: Int64.min ... Int64.max)), partialReference: nil, resource: resource, previewRepresentations: previews, videoThumbnails: [], immediateThumbnailData: nil, mimeType: "video/mp4", size: Int64(result.data.count), attributes: [
                        .FileName(fileName: "video.mp4"),
                        .Video(duration: min(60.0, result.duration), size: PixelDimensions(width: 400, height: 400), flags: [.instantRoundVideo], preloadSize: nil, coverTime: nil, videoCodec: nil)
                    ], alternativeRepresentations: [])
                    self.sendMessages([.message(text: "", attributes: [], inlineStickers: [:], mediaReference: .standalone(media: file), threadId: chatLocation.threadId, replyToMessageId: reply, replyToStoryId: nil, localGroupingKey: nil, correlationId: nil, bubbleUpEmojiOrStickersets: [])], media: true)
                    return true
                })
                let navigation = UINavigationController(rootViewController: editor)
                navigation.isModalInPresentation = true
                root.present(navigation, animated: true, completion: { [weak editor] in editor?.load(from: provider) })
            })
        })
        var config = PHPickerConfiguration()
        config.filter = .videos
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.isModalInPresentation = true
        picker.delegate = delegate
        self.astroRoundVideoPickerDelegate = delegate
        root.present(picker, animated: true)
    }
}
