import Foundation
import UIKit
import AVFoundation
import PhotosUI
import UniformTypeIdentifiers
import Display
import AccountContext
import ChatPresentationInterfaceState
import TelegramCore
import TelegramPresentationData
import SwiftSignalKit
import KyoSettings

private enum KyoRoundImportError: Error {
    case unsupported
}

private final class KyoRoundImportFile {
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
private final class KyoRoundPhotoPickerDelegate: NSObject, PHPickerViewControllerDelegate {
    let completion: (UIViewController, NSItemProvider?) -> Void

    init(completion: @escaping (UIViewController, NSItemProvider?) -> Void) {
        self.completion = completion
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        self.completion(picker, results.first?.itemProvider)
    }
}

@available(iOS 15.0, *)
private final class KyoRoundSource {
    let file: KyoRoundImportFile
    let asset: AVURLAsset
    let videoTrack: AVAssetTrack
    let audioTracks: [AVAssetTrack]
    let startTime: CMTime
    let duration: Double
    let transform: CGAffineTransform
    let orientedRect: CGRect

    init(file: KyoRoundImportFile, asset: AVURLAsset, videoTrack: AVAssetTrack, audioTracks: [AVAssetTrack], startTime: CMTime, duration: Double, transform: CGAffineTransform, orientedRect: CGRect) {
        self.file = file
        self.asset = asset
        self.videoTrack = videoTrack
        self.audioTracks = audioTracks
        self.startTime = startTime
        self.duration = duration
        self.transform = transform
        self.orientedRect = orientedRect
    }

    static func load(file: KyoRoundImportFile) async throws -> KyoRoundSource {
        let asset = AVURLAsset(url: file.url)
        guard try await asset.load(.isPlayable), try await asset.load(.hasProtectedContent) == false,
              let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw KyoRoundImportError.unsupported
        }
        // Reject reference movies, including an alternate or auxiliary track that
        // could ask AVFoundation to obtain samples from outside the chosen file.
        for candidate in try await asset.load(.tracks) {
            guard try await candidate.load(.isSelfContained) else { throw KyoRoundImportError.unsupported }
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
              KyoRoundImportGeometry.filledFrame(source: rect.size, side: 400.0, x: 0, y: 0) != nil else {
            throw KyoRoundImportError.unsupported
        }
        return KyoRoundSource(file: file, asset: asset, videoTrack: track, audioTracks: try await asset.loadTracks(withMediaType: .audio), startTime: start, duration: duration, transform: transform, orientedRect: rect)
    }
}

@available(iOS 15.0, *)
private struct KyoRoundResult {
    let file: KyoRoundImportFile
    let thumbnail: Data
    let duration: Double
}

@available(iOS 15.0, *)
private struct KyoRoundStyle {
    let background: UIColor
    let frame: UIColor?
    let padding: CGFloat
}

@available(iOS 15.0, *)
private final class KyoRoundImportEditor: UIViewController, UIDocumentPickerDelegate {
    private let strings: PresentationStrings
    private let accountCanExport: Signal<Bool, NoError>
    private let completion: (KyoRoundImportEditor, KyoRoundResult) -> Bool
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let preview = UIView()
    private let contentClip = UIView()
    private let padding = UISlider()
    private lazy var background = UISegmentedControl(items: [self.strings.kyoText("Chat.RoundStudio.Background.Black", "Black", "Чёрный"), self.strings.kyoText("Chat.RoundStudio.Background.White", "White", "Белый"), self.strings.kyoText("Appearance.Blue", "Blue", "Синий")])
    private lazy var border = UISegmentedControl(items: [self.strings.kyoText("Chat.RoundStudio.Frame.None", "None", "Нет"), self.strings.kyoText("Chat.RoundStudio.Frame.White", "White", "Белая"), self.strings.kyoText("Chat.RoundStudio.Frame.Black", "Black", "Чёрная")])
    private let start = UISlider()
    private let end = UISlider()
    private let horizontal = UISlider()
    private let vertical = UISlider()
    private let durationLabel = UILabel()
    private let status = UILabel()
    private let playButton = UIButton(type: .system)
    private let sendButton = UIButton(type: .system)
    private let saveButton = UIButton(type: .system)
    private let player = AVPlayer()
    private let playerLayer = AVPlayerLayer()
    private let activeAccount = Atomic(value: false)
    private var accountObserver: Disposable?
    private var invalidated = false
    private var providerProgress: Progress?
    private var prepareTask: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    private var source: KyoRoundSource?
    private var savedResult: KyoRoundResult?
    private var selection: Range<Double> = 0.0 ..< 0.0

    init(strings: PresentationStrings, accountCanExport: Signal<Bool, NoError>, completion: @escaping (KyoRoundImportEditor, KyoRoundResult) -> Bool) {
        self.strings = strings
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

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = self.strings.kyoText("Chat.RoundStudio.Title", "Video Message", "Видеосообщение")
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
        self.preview.addSubview(self.contentClip)
        self.contentClip.clipsToBounds = true
        self.contentClip.layer.addSublayer(self.playerLayer)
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
        self.addButton(self.playButton, title: self.strings.kyoText("Chat.RoundStudio.PlayFromStart", "Play from start", "Воспроизвести с начала"), action: #selector(self.play))
        self.durationLabel.textAlignment = .center
        self.durationLabel.font = .preferredFont(forTextStyle: .subheadline)
        self.stack.addArrangedSubview(self.durationLabel)
        self.addSlider(self.start, title: self.strings.kyoText("Chat.RoundStudio.TrimStart", "Trim start", "Начало"), action: #selector(self.updateTrim(_:)))
        self.addSlider(self.end, title: self.strings.kyoText("Chat.RoundStudio.TrimEnd", "Trim end", "Конец"), action: #selector(self.updateTrim(_:)))
        self.addSlider(self.horizontal, title: self.strings.kyoText("Chat.RoundStudio.HorizontalCrop", "Horizontal crop", "Кадр по горизонтали"), action: #selector(self.updateCrop))
        self.addSlider(self.vertical, title: self.strings.kyoText("Chat.RoundStudio.VerticalCrop", "Vertical crop", "Кадр по вертикали"), action: #selector(self.updateCrop))
        self.horizontal.minimumValue = -1.0
        self.horizontal.maximumValue = 1.0
        self.vertical.minimumValue = -1.0
        self.vertical.maximumValue = 1.0
        self.addSegments(self.background, title: self.strings.kyoText("Chat.RoundStudio.Background.Label", "Background", "Фон"))
        self.addSegments(self.border, title: self.strings.kyoText("Chat.RoundStudio.Frame.Label", "Frame", "Рамка"))
        self.addSlider(self.padding, title: self.strings.kyoText("Chat.RoundStudio.Padding", "Padding", "Отступы"), action: #selector(self.updateCrop))
        self.padding.maximumValue = 0.20
        self.addButton(self.sendButton, title: self.strings.kyoText("Chat.RoundStudio.Send", "Send Video Message", "Отправить кружок"), action: #selector(self.send))
        self.addButton(self.saveButton, title: self.strings.kyoText("Chat.RoundStudio.SaveToFiles", "Save to Files", "Сохранить в Файлы"), action: #selector(self.save))
        self.status.textAlignment = .center
        self.status.numberOfLines = 0
        self.status.text = self.strings.kyoText("Chat.RoundStudio.Reading", "Reading the selected clip…", "Открываю выбранное видео…")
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

    private func addSegments(_ control: UISegmentedControl, title: String) {
        let label = UILabel()
        label.text = title
        label.font = .preferredFont(forTextStyle: .subheadline)
        control.accessibilityLabel = title
        control.selectedSegmentIndex = 0
        control.addTarget(self, action: #selector(self.updateStyle), for: .valueChanged)
        self.stack.addArrangedSubview(label)
        self.stack.addArrangedSubview(control)
    }

    private var style: KyoRoundStyle {
        let background: UIColor
        switch self.background.selectedSegmentIndex {
        case 1: background = .white
        case 2: background = UIColor(red: 0.08, green: 0.16, blue: 0.34, alpha: 1.0)
        default: background = .black
        }
        let frame: UIColor?
        switch self.border.selectedSegmentIndex {
        case 1: frame = .white
        case 2: frame = .black
        default: frame = nil
        }
        return KyoRoundStyle(background: background, frame: frame, padding: CGFloat(self.padding.value))
    }

    @objc private func updateStyle() {
        if (self.border.selectedSegmentIndex > 0 || self.background.selectedSegmentIndex > 0) && self.padding.value == 0.0 {
            self.padding.value = 0.08
        }
        self.updateCrop()
    }

    func load(from provider: NSItemProvider) {
        self.loadViewIfNeeded()
        guard !self.invalidated else { return }
        guard provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) else {
            self.displayReadFailure()
            return
        }
        self.providerProgress = provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier, completionHandler: { [weak self] url, _ in
            let file: KyoRoundImportFile?
            do {
                guard let url, url.isFileURL else { throw KyoRoundImportError.unsupported }
                let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize, size > 0, size <= 250_000_000 else {
                    throw KyoRoundImportError.unsupported
                }
                let ext = ["mov", "mp4", "m4v"].contains(url.pathExtension.lowercased()) ? url.pathExtension.lowercased() : "mov"
                let temp = KyoRoundImportFile(fileExtension: ext)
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
                    guard let source = try? await KyoRoundSource.load(file: file), !Task.isCancelled else {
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
        self.status.text = self.strings.kyoText("Chat.RoundStudio.CannotOpen", "This clip can’t be opened. Choose an unprotected movie up to 10 minutes and 250 MB.", "Не удалось открыть клип. Выбери видео без защиты, не длиннее 10 минут и не больше 250 МБ.")
    }

    private func setEditingEnabled(_ enabled: Bool) {
        self.start.isEnabled = enabled
        self.end.isEnabled = enabled
        self.horizontal.isEnabled = enabled && (self.source?.orientedRect.width ?? 0) > (self.source?.orientedRect.height ?? 0)
        self.vertical.isEnabled = enabled && (self.source?.orientedRect.height ?? 0) > (self.source?.orientedRect.width ?? 0)
        self.playButton.isEnabled = enabled
        self.sendButton.isEnabled = enabled
        self.saveButton.isEnabled = enabled
        self.background.isEnabled = enabled
        self.border.isEnabled = enabled
        self.padding.isEnabled = enabled
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        self.preview.layer.cornerRadius = self.preview.bounds.width / 2.0
        self.updateCrop()
    }

    @objc private func updateCrop() {
        let style = self.style
        let outerSide = self.preview.bounds.width
        let inner = KyoRoundImportGeometry.innerFrame(side: outerSide, padding: style.padding)
        guard let source = self.source,
              let frame = KyoRoundImportGeometry.filledFrame(source: source.orientedRect.size, side: inner.width, x: CGFloat(self.horizontal.value), y: CGFloat(self.vertical.value)) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.preview.backgroundColor = style.background
        self.contentClip.frame = inner
        self.contentClip.layer.borderColor = style.frame?.cgColor
        self.contentClip.layer.borderWidth = style.frame == nil ? 0.0 : outerSide * 0.015
        self.playerLayer.frame = frame
        CATransaction.commit()
    }

    @objc private func updateTrim(_ sender: UISlider) {
        guard let source = self.source,
              let selection = KyoRoundImportGeometry.trim(start: Double(self.start.value), end: Double(self.end.value), duration: source.duration, changingStart: sender === self.start) else { return }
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
        let navigation = self.navigationController
        let root = self.viewIfLoaded?.window?.rootViewController ?? navigation?.presentingViewController
        self.invalidate()
        if let navigation, let root, root.presentedViewController === navigation {
            // Close the editor and an open Files sheet together, without dismissing another modal.
            root.dismiss(animated: true)
        }
    }

    @objc private func send() {
        self.render(saveOnly: false)
    }

    @objc private func save() {
        self.render(saveOnly: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        self.savedResult = nil
        self.status.text = urls.isEmpty ? nil : self.strings.kyoText("Chat.RoundStudio.SavedToFiles", "Saved to Files.", "Сохранено в Файлы.")
        self.setEditingEnabled(!self.invalidated)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        self.savedResult = nil
        self.status.text = nil
        self.setEditingEnabled(!self.invalidated)
    }

    private func render(saveOnly: Bool) {
        guard !self.invalidated, let source = self.source else { return }
        self.player.pause()
        self.setEditingEnabled(false)
        self.status.text = self.strings.kyoText("Chat.RoundStudio.Preparing", "Preparing the video message…", "Готовлю кружок…")
        let timeRange = CMTimeRange(start: self.time(self.selection.lowerBound), end: self.time(self.selection.upperBound))
        let x = CGFloat(self.horizontal.value)
        let y = CGFloat(self.vertical.value)
        let style = self.style
        self.exportTask = Task { @MainActor [weak self] in
            do {
                let result = try await Self.export(source: source, range: timeRange, x: x, y: y, style: style)
                try Task.checkCancellation()
                guard let self else { return }
                guard self.hasActivePresentation else {
                    self.setEditingEnabled(true)
                    self.status.text = ""
                    return
                }
                if saveOnly {
                    self.savedResult = result
                    let picker = UIDocumentPickerViewController(forExporting: [result.file.url], asCopy: true)
                    picker.delegate = self
                    picker.isModalInPresentation = true
                    self.present(picker, animated: true)
                } else if self.completion(self, result) {
                    self.dismiss(animated: true)
                } else {
                    self.setEditingEnabled(true)
                    self.status.text = self.strings.kyoText("Chat.RoundStudio.Unavailable", "Video messages are no longer available in this chat.", "В этом чате больше нельзя отправить кружок.")
                }
            } catch is CancellationError {
            } catch {
                if let self, !self.invalidated, !Task.isCancelled {
                    self.setEditingEnabled(true)
                    self.status.text = self.strings.kyoText("Chat.RoundStudio.CannotExport", "The clip could not be exported.", "Не удалось экспортировать клип.")
                }
            }
        }
    }

    private static func export(source: KyoRoundSource, range: CMTimeRange, x: CGFloat, y: CGFloat, style: KyoRoundStyle) async throws -> KyoRoundResult {
        let side: CGFloat = 400.0
        let inner = KyoRoundImportGeometry.innerFrame(side: side, padding: style.padding)
        let composition = AVMutableComposition()
        guard let frame = KyoRoundImportGeometry.filledFrame(source: source.orientedRect.size, side: inner.width, x: x, y: y),
              let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw KyoRoundImportError.unsupported
        }
        try videoTrack.insertTimeRange(range, of: source.videoTrack, at: .zero)
        if let sourceAudio = source.audioTracks.first {
            let audioRange = CMTimeRangeGetIntersection(range, otherRange: try await sourceAudio.load(.timeRange))
            if audioRange.duration > .zero {
                guard let audio = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                    throw KyoRoundImportError.unsupported
                }
                try audio.insertTimeRange(audioRange, of: sourceAudio, at: CMTimeSubtract(audioRange.start, range.start))
            }
        }
        let scale = inner.width / min(source.orientedRect.width, source.orientedRect.height)
        let transform = source.transform
            .concatenating(CGAffineTransform(translationX: -source.orientedRect.minX, y: -source.orientedRect.minY))
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: inner.minX + frame.minX, y: inner.minY + frame.minY))
        let videoComposition: AVVideoComposition
        let compositionRange = CMTimeRange(start: .zero, duration: range.duration)
        let size = CGSize(width: side, height: side)
        let animationTool = self.studioOverlay(size: size, inner: inner, style: style)
        if #available(iOS 26.0, *) {
            var layer = AVVideoCompositionLayerInstruction.Configuration(trackID: videoTrack.trackID)
            layer.setTransform(transform, at: .zero)
            let instruction = AVVideoCompositionInstruction(configuration: .init(layerInstructions: [.init(configuration: layer)], timeRange: compositionRange))
            var configuration = try await AVVideoComposition.Configuration(for: composition)
            configuration.frameDuration = CMTime(value: 1, timescale: 30)
            configuration.instructions = [instruction]
            configuration.renderSize = size
            configuration.animationTool = animationTool
            videoComposition = AVVideoComposition(configuration: configuration)
        } else {
            videoComposition = self.legacyComposition(track: videoTrack, range: compositionRange, size: size, transform: transform, animationTool: animationTool)
        }
        let file = KyoRoundImportFile(fileExtension: "mp4")
        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality), exporter.supportedFileTypes.contains(.mp4) else {
            throw KyoRoundImportError.unsupported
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
              size <= 24_000_000 else { throw KyoRoundImportError.unsupported }
        let generator = AVAssetImageGenerator(asset: thumbnailAsset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 320, height: 320)
        let image = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CGImage, Error>) in
            generator.generateCGImagesAsynchronously(forTimes: [NSValue(time: .zero)]) { _, image, _, _, error in
                if let image { continuation.resume(returning: image) }
                else { continuation.resume(throwing: error ?? KyoRoundImportError.unsupported) }
            }
        }
        guard let thumbnail = UIImage(cgImage: image).jpegData(compressionQuality: 0.65) else { throw KyoRoundImportError.unsupported }
        return KyoRoundResult(file: file, thumbnail: thumbnail, duration: actualDuration)
    }

    private static func studioOverlay(size: CGSize, inner: CGRect, style: KyoRoundStyle) -> AVVideoCompositionCoreAnimationTool? {
        guard inner.minX > 0 || style.frame != nil else { return nil }
        let canvas = CALayer()
        canvas.frame = CGRect(origin: .zero, size: size)
        let video = CALayer()
        video.frame = canvas.bounds
        canvas.addSublayer(video)
        let paddingFrames = [
            CGRect(x: 0, y: 0, width: size.width, height: inner.minY),
            CGRect(x: 0, y: inner.maxY, width: size.width, height: size.height - inner.maxY),
            CGRect(x: 0, y: inner.minY, width: inner.minX, height: inner.height),
            CGRect(x: inner.maxX, y: inner.minY, width: size.width - inner.maxX, height: inner.height)
        ]
        for frame in paddingFrames where !frame.isEmpty {
            let layer = CALayer()
            layer.frame = frame
            layer.backgroundColor = style.background.cgColor
            canvas.addSublayer(layer)
        }
        if let frame = style.frame {
            let border = CALayer()
            border.frame = inner
            border.borderColor = frame.cgColor
            border.borderWidth = size.width * 0.015
            canvas.addSublayer(border)
        }
        if #available(iOS 26.0, *) {
            return AVVideoCompositionCoreAnimationTool(configuration: .init(postProcessingAsVideoLayer: video, containingLayer: canvas))
        } else {
            return self.legacyStudioOverlay(video: video, canvas: canvas)
        }
    }

    @available(iOS, introduced: 15.0, deprecated: 26.0)
    private static func legacyStudioOverlay(video: CALayer, canvas: CALayer) -> AVVideoCompositionCoreAnimationTool {
        return AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: video, in: canvas)
    }

    @available(iOS, introduced: 15.0, deprecated: 26.0)
    private static func legacyComposition(track: AVCompositionTrack, range: CMTimeRange, size: CGSize, transform: CGAffineTransform, animationTool: AVVideoCompositionCoreAnimationTool?) -> AVVideoComposition {
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(transform, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = range
        instruction.layerInstructions = [layer]
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = size
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.instructions = [instruction]
        videoComposition.animationTool = animationTool
        return videoComposition
    }

}

extension ChatControllerImpl {
    var kyoCanImportRoundVideo: Bool {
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
    func kyoPresentRoundVideoPicker() {
        guard self.kyoCanImportRoundVideo, self.kyoRoundVideoPickerDelegate == nil,
              let chatNavigation = self.effectiveNavigationController, chatNavigation.topViewController === self,
              let root = self.viewIfLoaded?.window?.rootViewController, root.presentedViewController == nil,
              let peerId = self.chatLocation.peerId else { return }
        let chatLocation = self.chatLocation
        let reply = self.presentationInterfaceState.interfaceState.replyMessageSubject?.subjectModel
        let strings = self.presentationData.strings
        let delegate = KyoRoundPhotoPickerDelegate(completion: { [weak self, weak root] picker, provider in
            picker.dismiss(animated: true, completion: { [weak self, weak root] in
                guard let self else { return }
                self.kyoRoundVideoPickerDelegate = nil
                guard let provider, let root, self.kyoCanImportRoundVideo, self.chatLocation == chatLocation,
                      self.viewIfLoaded?.window?.rootViewController === root, root.presentedViewController == nil else { return }
                let shared = self.context.sharedContext
                let accountId = self.context.account.id
                let accountCanExport = combineLatest(shared.activeAccountContexts, shared.appLockContext.isPasscodeLocked, shared.applicationBindings.applicationIsActive)
                |> map { accounts, isLocked, isActive in
                    accounts.primary?.account.id == accountId && !isLocked && isActive
                }
                let editor = KyoRoundImportEditor(strings: strings, accountCanExport: accountCanExport, completion: { [weak self, weak root] editor, result in
                    guard let self, let root, editor.hasActivePresentation,
                          self.viewIfLoaded?.window?.rootViewController === root,
                          self.effectiveNavigationController?.topViewController === self,
                          self.chatLocation == chatLocation, self.chatLocation.peerId == peerId,
                          self.kyoCanImportRoundVideo else { return false }
                    let tempFile = result.file
                    let fileURL = tempFile.url
                    let thumbnailData = result.thumbnail
                    let duration = result.duration
                    DispatchQueue.global(qos: .userInitiated).async { [weak self, weak root, weak editor] in
                        let data = withExtendedLifetime(tempFile) {
                            try? Data(contentsOf: fileURL)
                        }
                        guard let data else {
                            DispatchQueue.main.async {
                                editor?.dismiss(animated: true)
                            }
                            return
                        }
                        DispatchQueue.main.async {
                            guard let self, let root,
                                  self.viewIfLoaded?.window?.rootViewController === root,
                                  self.chatLocation == chatLocation, self.chatLocation.peerId == peerId,
                                  self.kyoCanImportRoundVideo else { return }
                            let resource = LocalFileMediaResource(fileId: Int64.random(in: Int64.min ... Int64.max), size: Int64(data.count))
                            let thumbnail = LocalFileMediaResource(fileId: Int64.random(in: Int64.min ... Int64.max))
                            self.context.engine.resources.storeResourceData(id: EngineMediaResource.Id(resource.id), data: data, synchronous: true)
                            self.context.engine.resources.storeResourceData(id: EngineMediaResource.Id(thumbnail.id), data: thumbnailData)
                            let previews = [TelegramMediaImageRepresentation(dimensions: PixelDimensions(width: 320, height: 320), resource: thumbnail, progressiveSizes: [], immediateThumbnailData: nil, hasVideo: false, isPersonal: false)]
                            let file = TelegramMediaFile(fileId: EngineMedia.Id(namespace: Namespaces.Media.LocalFile, id: Int64.random(in: Int64.min ... Int64.max)), partialReference: nil, resource: resource, previewRepresentations: previews, videoThumbnails: [], immediateThumbnailData: nil, mimeType: "video/mp4", size: Int64(data.count), attributes: [
                                .FileName(fileName: "video.mp4"),
                                .Video(duration: min(60.0, duration), size: PixelDimensions(width: 400, height: 400), flags: [.instantRoundVideo], preloadSize: nil, coverTime: nil, videoCodec: nil)
                            ], alternativeRepresentations: [])
                            self.sendMessages([.message(text: "", attributes: [], inlineStickers: [:], mediaReference: .standalone(media: file), threadId: chatLocation.threadId, replyToMessageId: reply, replyToStoryId: nil, localGroupingKey: nil, correlationId: nil, bubbleUpEmojiOrStickersets: [])], media: true)
                        }
                    }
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
        self.kyoRoundVideoPickerDelegate = delegate
        root.present(picker, animated: true)
    }
}
