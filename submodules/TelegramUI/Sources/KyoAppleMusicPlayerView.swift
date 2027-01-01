import Foundation
import UIKit
import AVKit
import MediaPlayer
import TelegramUIPreferences

// KYOGRAM: Native Apple Music style Now Playing player view with animated color flow backdrop,
// online artwork fallback, synced karaoke lyrics mode, and crisp iOS 26 proportions.

struct KyoAppleMusicPlayerStrings: Equatable {
    var unknownTrack: String
    var unknownArtist: String
    var queue: String
    var nowPlaying: String
    var lyrics: String
    var shuffle: String
    var repeatMode: String
    var repeatOne: String
    var airPlay: String
    var moreOptions: String
    var addToProfile: String
    var removeFromProfile: String
    var previousTrack: String
    var nextTrack: String
    var play: String
    var pause: String
    var playbackPosition: String
    var lyricsStrings: KyoLyricsViewStrings
}

struct KyoAppleMusicPlayerState: Equatable {
    var trackKey: String
    var title: String?
    var performer: String?
    var isPlaying: Bool
    var isBuffering: Bool
    var timestamp: Double
    var generationTimestamp: Double
    var duration: Double
    var baseRate: Double
    var order: MusicPlaybackSettingsOrder
    var looping: MusicPlaybackSettingsLooping
    var savedMusic: Bool?
    var copyProtected: Bool
    var lyricsEnabled: Bool
    var emulateWords: Bool
    var strings: KyoAppleMusicPlayerStrings
}

private final class KyoDisplayLinkProxy: NSObject {
    weak var target: KyoAppleMusicPlayerView?

    init(target: KyoAppleMusicPlayerView) {
        self.target = target
    }

    @objc func tick() {
        self.target?.handleDisplayLinkTick()
    }
}

private final class KyoAppleMusicScrubberView: UIControl {
    var onSeek: ((Double) -> Void)?
    var onScrubStateChanged: ((Bool) -> Void)?

    private let trackBackground = UIView()
    private let trackBuffer = UIView()
    private let trackFill = UIView()
    private let elapsedLabel = UILabel()
    private let remainingLabel = UILabel()

    private(set) var isScrubbing = false
    private var currentProgress: CGFloat = 0.0
    private var bufferedProgress: CGFloat = 0.0
    private var duration: Double = 0.0
    private var currentTime: Double = 0.0
    private var lastElapsedText = ""
    private var lastRemainingText = ""

    private let idleBarHeight: CGFloat = 5.5
    private let activeBarHeight: CGFloat = 11.5
    private var dragStartX: CGFloat = 0.0
    private var dragStartProgress: CGFloat = 0.0
    private let feedback = UIImpactFeedbackGenerator(style: .light)

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isMultipleTouchEnabled = false
        self.backgroundColor = .clear

        self.trackBackground.backgroundColor = UIColor.white.withAlphaComponent(0.22)
        self.trackBackground.layer.cornerCurve = .continuous
        self.trackBackground.clipsToBounds = true
        self.trackBackground.isUserInteractionEnabled = false
        self.addSubview(self.trackBackground)

        self.trackBuffer.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        self.trackBuffer.layer.cornerCurve = .continuous
        self.trackBuffer.isUserInteractionEnabled = false
        self.trackBackground.addSubview(self.trackBuffer)

        self.trackFill.backgroundColor = UIColor.white.withAlphaComponent(0.92)
        self.trackFill.layer.cornerCurve = .continuous
        self.trackFill.isUserInteractionEnabled = false
        self.trackBackground.addSubview(self.trackFill)

        self.elapsedLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        self.elapsedLabel.textColor = UIColor.white.withAlphaComponent(0.62)
        self.elapsedLabel.layer.anchorPoint = CGPoint(x: 0.0, y: 0.0)
        self.elapsedLabel.isUserInteractionEnabled = false
        self.addSubview(self.elapsedLabel)

        self.remainingLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        self.remainingLabel.textColor = UIColor.white.withAlphaComponent(0.62)
        self.remainingLabel.textAlignment = .right
        self.remainingLabel.layer.anchorPoint = CGPoint(x: 1.0, y: 0.0)
        self.remainingLabel.isUserInteractionEnabled = false
        self.addSubview(self.remainingLabel)

        self.isAccessibilityElement = true
        self.accessibilityTraits = [.adjustable]

        let pan = UIPanGestureRecognizer(target: self, action: #selector(self.handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        self.addGestureRecognizer(pan)

        let tap = UITapGestureRecognizer(target: self, action: #selector(self.handleTap(_:)))
        self.addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(currentTime: Double, duration: Double, bufferedFraction: CGFloat? = nil, accessibilityLabel: String) {
        if self.isScrubbing {
            return
        }
        self.duration = max(0.0, duration)
        self.currentTime = max(0.0, min(self.duration > 0.0 ? self.duration : currentTime, currentTime))
        self.currentProgress = self.duration > 0.0 ? CGFloat(self.currentTime / self.duration) : 0.0
        if let bufferedFraction {
            self.bufferedProgress = max(0.0, min(1.0, bufferedFraction))
        }
        self.accessibilityLabel = accessibilityLabel
        self.updateTimeLabels()
        self.layoutBar()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.layoutBar()
        self.layoutTimeLabels()
    }

    private func layoutBar() {
        let width = self.bounds.width
        let barHeight = self.isScrubbing ? self.activeBarHeight : self.idleBarHeight
        let barY = 12.0 - barHeight * 0.5
        self.trackBackground.frame = CGRect(x: 0.0, y: barY, width: width, height: barHeight)
        self.trackBackground.layer.cornerRadius = barHeight * 0.5

        let bufferWidth = width * max(0.0, min(1.0, self.bufferedProgress))
        self.trackBuffer.frame = CGRect(x: 0.0, y: 0.0, width: bufferWidth, height: barHeight)
        self.trackBuffer.layer.cornerRadius = barHeight * 0.5

        let fillWidth = width * max(0.0, min(1.0, self.currentProgress))
        self.trackFill.frame = CGRect(x: 0.0, y: 0.0, width: fillWidth, height: barHeight)
        self.trackFill.layer.cornerRadius = barHeight * 0.5
    }

    private func layoutTimeLabels() {
        let labelY: CGFloat = self.isScrubbing ? 26.0 : 23.0
        let elapsedSize = self.elapsedLabel.intrinsicContentSize
        self.elapsedLabel.bounds = CGRect(origin: .zero, size: elapsedSize)
        self.elapsedLabel.layer.position = CGPoint(x: 0.0, y: labelY)

        let remainingSize = self.remainingLabel.intrinsicContentSize
        self.remainingLabel.bounds = CGRect(origin: .zero, size: remainingSize)
        self.remainingLabel.layer.position = CGPoint(x: self.bounds.width, y: labelY)
    }

    private func updateTimeLabels() {
        let elapsed = Self.formatTime(self.currentTime)
        let remainingValue = max(0.0, self.duration - self.currentTime)
        let remaining = self.duration > 0.0 ? "-\(Self.formatTime(remainingValue))" : "-0:00"
        if elapsed != self.lastElapsedText {
            self.lastElapsedText = elapsed
            self.elapsedLabel.text = elapsed
        }
        if remaining != self.lastRemainingText {
            self.lastRemainingText = remaining
            self.remainingLabel.text = remaining
        }
        self.accessibilityValue = "\(elapsed) / \(Self.formatTime(self.duration))"
        self.layoutTimeLabels()
    }

    private func setBarExpanded(_ expanded: Bool) {
        let apply = {
            self.layoutBar()
            self.layoutTimeLabels()
            self.elapsedLabel.textColor = UIColor.white.withAlphaComponent(expanded ? 0.96 : 0.62)
            self.remainingLabel.textColor = UIColor.white.withAlphaComponent(expanded ? 0.96 : 0.62)
            self.trackFill.backgroundColor = expanded ? UIColor.white : UIColor.white.withAlphaComponent(0.92)
        }
        if UIAccessibility.isReduceMotionEnabled {
            apply()
        } else {
            UIView.animate(withDuration: 0.28, delay: 0.0, usingSpringWithDamping: 0.78, initialSpringVelocity: 0.3, options: [.beginFromCurrentState, .allowUserInteraction], animations: apply)
        }
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard self.duration > 0.0, self.bounds.width > 1.0 else { return }
        let x = max(0.0, min(self.bounds.width, recognizer.location(in: self).x))
        let progress = x / self.bounds.width
        let targetTime = Double(progress) * self.duration
        self.currentProgress = progress
        self.currentTime = targetTime
        self.updateTimeLabels()
        self.layoutBar()
        self.feedback.impactOccurred()
        self.onSeek?(targetTime)
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        guard self.duration > 0.0, self.bounds.width > 1.0 else { return }
        switch recognizer.state {
        case .began:
            self.isScrubbing = true
            self.dragStartX = recognizer.location(in: self).x
            self.dragStartProgress = self.currentProgress
            self.feedback.impactOccurred()
            self.onScrubStateChanged?(true)
            self.setBarExpanded(true)
        case .changed:
            let delta = recognizer.location(in: self).x - self.dragStartX
            let progress = max(0.0, min(1.0, self.dragStartProgress + delta / self.bounds.width))
            self.currentProgress = progress
            self.currentTime = Double(progress) * self.duration
            self.updateTimeLabels()
            self.layoutBar()
        case .ended, .cancelled, .failed:
            let targetTime = self.currentTime
            self.isScrubbing = false
            self.onScrubStateChanged?(false)
            self.setBarExpanded(false)
            self.onSeek?(targetTime)
        default:
            break
        }
    }

    override func accessibilityIncrement() {
        guard self.duration > 0.0 else { return }
        let target = min(self.duration, self.currentTime + 15.0)
        self.currentTime = target
        self.currentProgress = CGFloat(target / self.duration)
        self.updateTimeLabels()
        self.layoutBar()
        self.onSeek?(target)
    }

    override func accessibilityDecrement() {
        guard self.duration > 0.0 else { return }
        let target = max(0.0, self.currentTime - 15.0)
        self.currentTime = target
        self.currentProgress = CGFloat(target / self.duration)
        self.updateTimeLabels()
        self.layoutBar()
        self.onSeek?(target)
    }

    private static func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0.0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%d:%02d", minutes, secs)
        }
    }
}

private final class KyoAppleMusicVolumeView: UIView {
    private let minIcon = UIImageView()
    private let maxIcon = UIImageView()
    private let volumeContainer = UIView()
    private let volumeView = MPVolumeView()
    private var configuredSlider = false
    private let idleTrackHeight: CGFloat = 5.5
    private let activeTrackHeight: CGFloat = 9.5

    override init(frame: CGRect) {
        super.init(frame: frame)

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 11.5, weight: .semibold)
        self.minIcon.image = UIImage(systemName: "speaker.fill", withConfiguration: symbolConfig)
        self.minIcon.tintColor = UIColor.white.withAlphaComponent(0.56)
        self.minIcon.contentMode = .scaleAspectFit
        self.addSubview(self.minIcon)

        self.maxIcon.image = UIImage(systemName: "speaker.wave.3.fill", withConfiguration: symbolConfig)
        self.maxIcon.tintColor = UIColor.white.withAlphaComponent(0.56)
        self.maxIcon.contentMode = .scaleAspectFit
        self.addSubview(self.maxIcon)

        self.volumeContainer.backgroundColor = .clear
        self.addSubview(self.volumeContainer)

        self.volumeView.tintColor = UIColor.white.withAlphaComponent(0.92)
        self.volumeView.backgroundColor = .clear
        self.volumeContainer.addSubview(self.volumeView)

        self.styleSliderIfNeeded()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let iconSize: CGFloat = 16.0
        let centerY = self.bounds.height * 0.5
        self.minIcon.frame = CGRect(x: 0.0, y: centerY - iconSize * 0.5, width: iconSize, height: iconSize)
        self.maxIcon.frame = CGRect(x: self.bounds.width - iconSize, y: centerY - iconSize * 0.5, width: iconSize, height: iconSize)

        let sliderLeft = iconSize + 12.0
        let sliderWidth = max(0.0, self.bounds.width - (iconSize + 12.0) * 2.0)
        self.volumeContainer.frame = CGRect(x: sliderLeft, y: 0.0, width: sliderWidth, height: self.bounds.height)
        self.volumeView.frame = CGRect(x: 0.0, y: (self.bounds.height - 28.0) * 0.5, width: sliderWidth, height: 28.0)
        self.styleSliderIfNeeded()
    }

    private func styleSliderIfNeeded() {
        var foundSlider: UISlider?
        for subview in self.volumeView.subviews {
            if let slider = subview as? UISlider {
                foundSlider = slider
            } else if let button = subview as? UIButton {
                button.isHidden = true
                button.isUserInteractionEnabled = false
            }
        }
        guard let slider = foundSlider, !self.configuredSlider else { return }
        self.configuredSlider = true
        self.applyTrackHeight(self.idleTrackHeight, to: slider)
        slider.setThumbImage(self.makeClearThumb(), for: .normal)
        slider.setThumbImage(self.makeClearThumb(), for: .highlighted)
        slider.addTarget(self, action: #selector(self.volumeDragBegan(_:)), for: .touchDown)
        slider.addTarget(self, action: #selector(self.volumeDragEnded(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
    }

    @objc private func volumeDragBegan(_ slider: UISlider) {
        self.applyTrackHeight(self.activeTrackHeight, to: slider)
        UIView.animate(withDuration: 0.2) {
            self.minIcon.tintColor = UIColor.white.withAlphaComponent(0.92)
            self.maxIcon.tintColor = UIColor.white.withAlphaComponent(0.92)
        }
    }

    @objc private func volumeDragEnded(_ slider: UISlider) {
        self.applyTrackHeight(self.idleTrackHeight, to: slider)
        UIView.animate(withDuration: 0.25) {
            self.minIcon.tintColor = UIColor.white.withAlphaComponent(0.56)
            self.maxIcon.tintColor = UIColor.white.withAlphaComponent(0.56)
        }
    }

    private func applyTrackHeight(_ height: CGFloat, to slider: UISlider) {
        slider.setMinimumTrackImage(self.makeCapsuleTrack(height: height, color: UIColor.white.withAlphaComponent(0.92)), for: .normal)
        slider.setMaximumTrackImage(self.makeCapsuleTrack(height: height, color: UIColor.white.withAlphaComponent(0.22)), for: .normal)
    }

    private func makeCapsuleTrack(height: CGFloat, color: UIColor) -> UIImage? {
        let size = CGSize(width: 24.0, height: height)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { _ in
            let path = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: height * 0.5)
            color.setFill()
            path.fill()
        }
        return image.resizableImage(withCapInsets: UIEdgeInsets(top: 0.0, left: height * 0.5, bottom: 0.0, right: height * 0.5), resizingMode: .stretch)
    }

    private func makeClearThumb() -> UIImage? {
        let size = CGSize(width: 12.0, height: 28.0)
        return UIGraphicsImageRenderer(size: size).image { _ in }
    }
}

private final class KyoPressScaleButton: UIButton {
    var pressScale: CGFloat = 0.86
    private let rippleLayer = CALayer()
    var showsRipple = false {
        didSet {
            self.rippleLayer.isHidden = !self.showsRipple
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.rippleLayer.backgroundColor = UIColor.white.withAlphaComponent(0.16).cgColor
        self.rippleLayer.opacity = 0.0
        self.rippleLayer.isHidden = true
        self.layer.insertSublayer(self.rippleLayer, at: 0)
        self.addTarget(self, action: #selector(self.touchDown), for: [.touchDown, .touchDragEnter])
        self.addTarget(self, action: #selector(self.touchUp), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let side = min(self.bounds.width, self.bounds.height)
        self.rippleLayer.bounds = CGRect(x: 0.0, y: 0.0, width: side, height: side)
        self.rippleLayer.position = CGPoint(x: self.bounds.midX, y: self.bounds.midY)
        self.rippleLayer.cornerRadius = side * 0.5
    }

    @objc private func touchDown() {
        let animate = {
            self.transform = CGAffineTransform(scaleX: self.pressScale, y: self.pressScale)
        }
        if UIAccessibility.isReduceMotionEnabled {
            animate()
        } else {
            UIView.animate(withDuration: 0.14, delay: 0.0, options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut], animations: animate)
        }
        if self.showsRipple {
            self.rippleLayer.opacity = 1.0
        }
    }

    @objc private func touchUp() {
        let animate = {
            self.transform = .identity
        }
        if UIAccessibility.isReduceMotionEnabled {
            animate()
        } else {
            UIView.animate(withDuration: 0.42, delay: 0.0, usingSpringWithDamping: 0.68, initialSpringVelocity: 0.4, options: [.beginFromCurrentState, .allowUserInteraction], animations: animate)
        }
        if self.showsRipple {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = self.rippleLayer.opacity
            fade.toValue = 0.0
            fade.duration = 0.25
            self.rippleLayer.opacity = 0.0
            self.rippleLayer.add(fade, forKey: "rippleFade")
        }
    }
}

final class KyoAppleMusicPlayerView: UIView, UIGestureRecognizerDelegate {
    var onDismiss: (() -> Void)?
    var onDismissProgress: ((CGFloat) -> Void)?
    var onTogglePlayPause: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onNext: (() -> Void)?
    var onSeek: ((Double) -> Void)?
    var onToggleQueue: (() -> Void)?
    var onToggleSaved: (() -> Void)?
    var onMoreTapped: ((UIView) -> Void)?
    var onArtistTapped: ((String) -> Void)?
    var onRetryLyrics: (() -> Void)?

    // Backdrop layers
    private let flowLayer = KyoMusicFlowLayer()
    private let reducedTransparencyLayer = CAGradientLayer()

    private let contentContainer = UIView()
    private let grabberView = UIView()

    // Artwork Mode views
    private let artworkShadowView = UIView()
    private let artworkCardView = UIView()
    private let artworkPlaceholderGradient = CAGradientLayer()
    private let artworkPlaceholderIcon = UIImageView()
    private let artworkImageView = UIImageView()

    private let titleLabel = UILabel()
    private let artistButton = KyoPressScaleButton(type: .system)
    private let saveButton = KyoPressScaleButton(type: .system)
    private let moreButton = KyoPressScaleButton(type: .system)

    // Lyrics Mode views
    private let lyricsHeaderContainer = UIView()
    private let miniArtworkCard = UIView()
    private let miniArtworkPlaceholder = UIImageView()
    private let miniArtworkImageView = UIImageView()
    private let miniTitleLabel = UILabel()
    private let miniArtistLabel = UILabel()
    private let miniMoreButton = KyoPressScaleButton(type: .system)
    private let lyricsView = KyoKaraokeLyricsView()

    // Shared playback controls
    private let scrubberView = KyoAppleMusicScrubberView()
    private let previousButton = KyoPressScaleButton(type: .system)
    private let playPauseButton = KyoPressScaleButton(type: .system)
    private let nextButton = KyoPressScaleButton(type: .system)
    private let volumeView = KyoAppleMusicVolumeView()

    // Clean Apple Music 3-button bottom bar: Lyrics · AirPlay · Queue
    private let lyricsToggleButton = KyoPressScaleButton(type: .system)
    private let airPlayContainer = UIView()
    private let routePickerView = AVRoutePickerView()
    private let queueButton = KyoPressScaleButton(type: .system)

    private let haptic = UIImpactFeedbackGenerator(style: .light)
    private var dismissPan: UIPanGestureRecognizer?

    private var state: KyoAppleMusicPlayerState?
    private var currentArtwork: UIImage?
    private var isLyricsVisible = false
    private var isArtworkExpanded: Bool?
    private var lastIsPlayingIcon: Bool?
    private var displayLink: CADisplayLink?
    private var isAppActive = true
    private var safeInsets = UIEdgeInsets.zero
    private var lastTitleText = ""
    private var lastArtistText = ""
    private var pendingSeekTime: Double?
    private var pendingSeekDeadline: CFTimeInterval = 0.0

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.clipsToBounds = true
        self.layer.cornerCurve = .continuous
        self.backgroundColor = UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1.0)

        self.reducedTransparencyLayer.startPoint = CGPoint(x: 0.2, y: 0.0)
        self.reducedTransparencyLayer.endPoint = CGPoint(x: 0.8, y: 1.0)
        self.layer.addSublayer(self.reducedTransparencyLayer)

        self.layer.addSublayer(self.flowLayer)

        self.contentContainer.backgroundColor = .clear
        self.addSubview(self.contentContainer)

        self.grabberView.backgroundColor = UIColor.white.withAlphaComponent(0.38)
        self.grabberView.layer.cornerRadius = 2.5
        self.grabberView.layer.cornerCurve = .continuous
        let grabberTap = UITapGestureRecognizer(target: self, action: #selector(self.handleDismissTap))
        self.grabberView.addGestureRecognizer(grabberTap)
        self.contentContainer.addSubview(self.grabberView)

        self.setupArtworkViews()
        self.setupLyricsViews()
        self.setupControlViews()

        let pan = UIPanGestureRecognizer(target: self, action: #selector(self.handleDismissPan(_:)))
        pan.delegate = self
        self.dismissPan = pan
        self.addGestureRecognizer(pan)

        self.applyPalette(.defaultAmbient, animated: false)
        self.updateReduceTransparencyState()
        self.applyModeVisibility(animated: false)

        NotificationCenter.default.addObserver(self, selector: #selector(self.handleAppDidBecomeActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.handleAppDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.handleAccessibilityChanged), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.handleAccessibilityChanged), name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.handleAccessibilityChanged), name: .NSProcessInfoPowerStateDidChange, object: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        self.displayLink?.invalidate()
    }

    private func setupArtworkViews() {
        self.artworkShadowView.backgroundColor = .clear
        self.artworkShadowView.layer.shadowColor = UIColor.black.cgColor
        self.artworkShadowView.layer.shadowOpacity = 0.44
        self.artworkShadowView.layer.shadowRadius = 26.0
        self.artworkShadowView.layer.shadowOffset = CGSize(width: 0.0, height: 18.0)
        self.contentContainer.addSubview(self.artworkShadowView)

        // Refined dark translucent glass placeholder card (never a flat bright gray block).
        self.artworkCardView.backgroundColor = UIColor(white: 1.0, alpha: 0.07)
        self.artworkCardView.layer.cornerRadius = 12.0
        self.artworkCardView.layer.cornerCurve = .continuous
        self.artworkCardView.layer.borderWidth = 0.75
        self.artworkCardView.layer.borderColor = UIColor.white.withAlphaComponent(0.14).cgColor
        self.artworkCardView.clipsToBounds = true
        self.artworkShadowView.addSubview(self.artworkCardView)

        self.artworkPlaceholderGradient.type = .radial
        self.artworkPlaceholderGradient.startPoint = CGPoint(x: 0.35, y: 0.28)
        self.artworkPlaceholderGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        self.artworkPlaceholderGradient.colors = [
            UIColor.white.withAlphaComponent(0.13).cgColor,
            UIColor.white.withAlphaComponent(0.05).cgColor,
            UIColor.black.withAlphaComponent(0.18).cgColor
        ]
        self.artworkPlaceholderGradient.locations = [0.0, 0.55, 1.0]
        self.artworkCardView.layer.addSublayer(self.artworkPlaceholderGradient)

        let noteConfig = UIImage.SymbolConfiguration(pointSize: 58.0, weight: .medium)
        self.artworkPlaceholderIcon.image = UIImage(systemName: "music.note", withConfiguration: noteConfig)
        self.artworkPlaceholderIcon.tintColor = UIColor.white.withAlphaComponent(0.44)
        self.artworkPlaceholderIcon.contentMode = .scaleAspectFit
        self.artworkCardView.addSubview(self.artworkPlaceholderIcon)

        self.artworkImageView.contentMode = .scaleAspectFill
        self.artworkImageView.clipsToBounds = true
        self.artworkImageView.alpha = 0.0
        self.artworkCardView.addSubview(self.artworkImageView)

        self.titleLabel.font = UIFont.systemFont(ofSize: 21.0, weight: .bold)
        self.titleLabel.textColor = .white
        self.titleLabel.numberOfLines = 1
        self.titleLabel.lineBreakMode = .byTruncatingTail
        self.titleLabel.layer.anchorPoint = CGPoint(x: 0.0, y: 0.0)
        self.contentContainer.addSubview(self.titleLabel)

        self.artistButton.pressScale = 0.96
        self.artistButton.contentHorizontalAlignment = .leading
        self.artistButton.titleLabel?.font = UIFont.systemFont(ofSize: 17.5, weight: .regular)
        self.artistButton.titleLabel?.lineBreakMode = .byTruncatingTail
        self.artistButton.setTitleColor(UIColor.white.withAlphaComponent(0.70), for: .normal)
        self.artistButton.layer.anchorPoint = CGPoint(x: 0.0, y: 0.0)
        self.artistButton.addTarget(self, action: #selector(self.handleArtistTap), for: .touchUpInside)
        self.contentContainer.addSubview(self.artistButton)

        for button in [self.saveButton, self.moreButton] {
            button.backgroundColor = UIColor.white.withAlphaComponent(0.15)
            button.tintColor = .white
            button.layer.cornerRadius = 15.0
            button.layer.cornerCurve = .continuous
            button.pressScale = 0.88
            self.contentContainer.addSubview(button)
        }
        self.saveButton.addTarget(self, action: #selector(self.handleSaveTap), for: .touchUpInside)
        self.moreButton.setImage(UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14.0, weight: .bold)), for: .normal)
        self.moreButton.addTarget(self, action: #selector(self.handleMoreTap), for: .touchUpInside)
    }

    private func setupLyricsViews() {
        self.lyricsHeaderContainer.backgroundColor = .clear
        self.lyricsHeaderContainer.alpha = 0.0
        self.lyricsHeaderContainer.isHidden = true
        self.contentContainer.addSubview(self.lyricsHeaderContainer)

        self.miniArtworkCard.backgroundColor = UIColor.white.withAlphaComponent(0.10)
        self.miniArtworkCard.layer.cornerRadius = 8.0
        self.miniArtworkCard.layer.cornerCurve = .continuous
        self.miniArtworkCard.layer.borderWidth = 0.5
        self.miniArtworkCard.layer.borderColor = UIColor.white.withAlphaComponent(0.16).cgColor
        self.miniArtworkCard.clipsToBounds = true
        let miniTap = UITapGestureRecognizer(target: self, action: #selector(self.handleCloseLyricsTap))
        self.miniArtworkCard.addGestureRecognizer(miniTap)
        self.lyricsHeaderContainer.addSubview(self.miniArtworkCard)

        let miniNoteConfig = UIImage.SymbolConfiguration(pointSize: 20.0, weight: .medium)
        self.miniArtworkPlaceholder.image = UIImage(systemName: "music.note", withConfiguration: miniNoteConfig)
        self.miniArtworkPlaceholder.tintColor = UIColor.white.withAlphaComponent(0.46)
        self.miniArtworkPlaceholder.contentMode = .scaleAspectFit
        self.miniArtworkCard.addSubview(self.miniArtworkPlaceholder)

        self.miniArtworkImageView.contentMode = .scaleAspectFill
        self.miniArtworkImageView.clipsToBounds = true
        self.miniArtworkImageView.alpha = 0.0
        self.miniArtworkCard.addSubview(self.miniArtworkImageView)

        self.miniTitleLabel.font = UIFont.systemFont(ofSize: 16.0, weight: .bold)
        self.miniTitleLabel.textColor = .white
        self.miniTitleLabel.numberOfLines = 1
        self.miniTitleLabel.lineBreakMode = .byTruncatingTail
        self.lyricsHeaderContainer.addSubview(self.miniTitleLabel)

        self.miniArtistLabel.font = UIFont.systemFont(ofSize: 14.5, weight: .medium)
        self.miniArtistLabel.textColor = UIColor.white.withAlphaComponent(0.68)
        self.miniArtistLabel.numberOfLines = 1
        self.miniArtistLabel.lineBreakMode = .byTruncatingTail
        self.lyricsHeaderContainer.addSubview(self.miniArtistLabel)

        self.miniMoreButton.backgroundColor = UIColor.white.withAlphaComponent(0.15)
        self.miniMoreButton.tintColor = .white
        self.miniMoreButton.layer.cornerRadius = 15.0
        self.miniMoreButton.layer.cornerCurve = .continuous
        self.miniMoreButton.pressScale = 0.88
        self.miniMoreButton.setImage(UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14.0, weight: .bold)), for: .normal)
        self.miniMoreButton.addTarget(self, action: #selector(self.handleMiniMoreTap), for: .touchUpInside)
        self.lyricsHeaderContainer.addSubview(self.miniMoreButton)

        self.lyricsView.alpha = 0.0
        self.lyricsView.isHidden = true
        self.lyricsView.onSeek = { [weak self] targetTime in
            guard let self else { return }
            self.pendingSeekTime = targetTime
            self.pendingSeekDeadline = CACurrentMediaTime() + 0.75
            self.onSeek?(targetTime)
        }
        self.lyricsView.onRetry = { [weak self] in
            self?.onRetryLyrics?()
        }
        self.contentContainer.addSubview(self.lyricsView)
    }

    private func setupControlViews() {
        self.scrubberView.onSeek = { [weak self] targetTime in
            guard let self else { return }
            self.pendingSeekTime = targetTime
            self.pendingSeekDeadline = CACurrentMediaTime() + 0.75
            self.onSeek?(targetTime)
        }
        self.scrubberView.onScrubStateChanged = { [weak self] _ in
            self?.updateDisplayLink()
        }
        self.contentContainer.addSubview(self.scrubberView)

        let sideTransportConfig = UIImage.SymbolConfiguration(pointSize: 24.0, weight: .semibold)
        self.previousButton.setImage(UIImage(systemName: "backward.fill", withConfiguration: sideTransportConfig), for: .normal)
        self.nextButton.setImage(UIImage(systemName: "forward.fill", withConfiguration: sideTransportConfig), for: .normal)
        for button in [self.previousButton, self.playPauseButton, self.nextButton] {
            button.tintColor = .white
            button.showsRipple = true
            button.pressScale = 0.84
            self.contentContainer.addSubview(button)
        }
        self.previousButton.addTarget(self, action: #selector(self.handlePreviousTap), for: .touchUpInside)
        self.playPauseButton.addTarget(self, action: #selector(self.handlePlayPauseTap), for: .touchUpInside)
        self.nextButton.addTarget(self, action: #selector(self.handleNextTap), for: .touchUpInside)
        self.updatePlayPauseIcon(isPlaying: false, animated: false)

        self.contentContainer.addSubview(self.volumeView)

        let utilConfig = UIImage.SymbolConfiguration(pointSize: 18.0, weight: .semibold)
        self.lyricsToggleButton.setImage(UIImage(systemName: "quote.bubble", withConfiguration: utilConfig), for: .normal)
        self.queueButton.setImage(UIImage(systemName: "list.bullet", withConfiguration: utilConfig), for: .normal)
        for button in [self.lyricsToggleButton, self.queueButton] {
            button.layer.cornerRadius = 11.0
            button.layer.cornerCurve = .continuous
            button.pressScale = 0.86
            button.tintColor = UIColor.white.withAlphaComponent(0.68)
            self.contentContainer.addSubview(button)
        }
        self.lyricsToggleButton.addTarget(self, action: #selector(self.handleLyricsToggleTap), for: .touchUpInside)
        self.queueButton.addTarget(self, action: #selector(self.handleQueueTap), for: .touchUpInside)

        self.routePickerView.prioritizesVideoDevices = false
        self.routePickerView.tintColor = UIColor.white.withAlphaComponent(0.68)
        self.routePickerView.activeTintColor = .white
        self.airPlayContainer.addSubview(self.routePickerView)
        self.contentContainer.addSubview(self.airPlayContainer)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if self.window == nil {
            self.displayLink?.invalidate()
            self.displayLink = nil
            self.flowLayer.isMoving = false
        } else {
            self.updateDisplayLink()
            self.updateBackdropMotion()
        }
    }

    func updateSafeInsets(_ insets: UIEdgeInsets) {
        if self.safeInsets != insets {
            self.safeInsets = insets
            self.setNeedsLayout()
        }
    }

    func updateLyrics(trackKey: String, status: KyoLyricsStatus, result: KyoLyricsResult?) {
        guard let state = self.state else { return }
        self.lyricsView.setLyricsState(
            trackKey: trackKey,
            status: status,
            result: result,
            emulateWords: state.emulateWords,
            strings: state.strings.lyricsStrings
        )
    }

    func updateState(_ state: KyoAppleMusicPlayerState, animated: Bool) {
        let previousState = self.state
        self.state = state

        if !state.lyricsEnabled && self.isLyricsVisible {
            self.setLyricsVisible(false, animated: animated)
        }
        if previousState?.emulateWords != state.emulateWords {
            self.lyricsView.setEmulateWords(state.emulateWords)
        }

        let title = (state.title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? state.strings.unknownTrack
        let performer = (state.performer?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? state.strings.unknownArtist

        if title != self.lastTitleText {
            self.lastTitleText = title
            self.titleLabel.text = title
            self.miniTitleLabel.text = title
            self.setNeedsLayout()
        }
        if performer != self.lastArtistText {
            self.lastArtistText = performer
            self.artistButton.setTitle(performer, for: .normal)
            self.artistButton.isEnabled = state.performer != nil && !(state.performer?.isEmpty ?? true)
            self.miniArtistLabel.text = performer
            self.setNeedsLayout()
        }

        if let saved = state.savedMusic {
            self.saveButton.isHidden = self.isLyricsVisible
            let symbol = saved ? "checkmark" : "plus"
            self.saveButton.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14.0, weight: .bold)), for: .normal)
            self.saveButton.backgroundColor = saved ? UIColor.white.withAlphaComponent(0.28) : UIColor.white.withAlphaComponent(0.15)
            self.saveButton.accessibilityLabel = saved ? state.strings.removeFromProfile : state.strings.addToProfile
        } else {
            self.saveButton.isHidden = true
        }

        self.moreButton.accessibilityLabel = state.strings.moreOptions
        self.miniMoreButton.accessibilityLabel = state.strings.moreOptions
        self.previousButton.accessibilityLabel = state.strings.previousTrack
        self.nextButton.accessibilityLabel = state.strings.nextTrack
        self.playPauseButton.accessibilityLabel = state.isPlaying ? state.strings.pause : state.strings.play
        self.lyricsToggleButton.accessibilityLabel = state.strings.lyrics
        self.routePickerView.accessibilityLabel = state.strings.airPlay
        self.queueButton.accessibilityLabel = state.strings.queue

        self.lyricsToggleButton.isHidden = !state.lyricsEnabled
        self.updateLyricsButtonAppearance()

        self.updatePlayPauseIcon(isPlaying: state.isPlaying, animated: animated && previousState?.isPlaying != state.isPlaying)
        self.updateArtworkScale(isPlaying: state.isPlaying, animated: animated)

        let now = CACurrentMediaTime()
        if let pending = self.pendingSeekTime, now < self.pendingSeekDeadline {
            if abs(state.timestamp - pending) < 1.0 {
                self.pendingSeekTime = nil
            }
        } else {
            self.pendingSeekTime = nil
        }

        let displayedTime = self.pendingSeekTime ?? self.interpolatedTime(for: state)
        self.scrubberView.update(currentTime: displayedTime, duration: state.duration, accessibilityLabel: state.strings.playbackPosition)
        self.lyricsView.updatePlayback(positionMs: displayedTime * 1000.0, isPlaying: state.isPlaying && !state.isBuffering)

        if previousState?.isPlaying != state.isPlaying || previousState?.lyricsEnabled != state.lyricsEnabled {
            self.updateDisplayLink()
            self.updateBackdropMotion()
            self.setNeedsLayout()
        }
    }

    func setArtwork(_ image: UIImage?, palette: KyoMusicArtworkPalette? = nil, animated: Bool = true) {
        let imageChanged = self.currentArtwork !== image
        self.currentArtwork = image

        if imageChanged {
            let applyForeground = {
                self.artworkImageView.image = image
                self.artworkImageView.alpha = image != nil ? 1.0 : 0.0
                self.artworkPlaceholderIcon.alpha = image != nil ? 0.0 : 1.0
                self.artworkPlaceholderGradient.opacity = image != nil ? 0.0 : 1.0
                self.artworkCardView.layer.borderColor = UIColor.white.withAlphaComponent(image != nil ? 0.08 : 0.14).cgColor

                self.miniArtworkImageView.image = image
                self.miniArtworkImageView.alpha = image != nil ? 1.0 : 0.0
                self.miniArtworkPlaceholder.alpha = image != nil ? 0.0 : 1.0
            }
            if animated && !UIAccessibility.isReduceMotionEnabled {
                UIView.transition(with: self.artworkCardView, duration: 0.32, options: [.transitionCrossDissolve, .allowUserInteraction], animations: applyForeground)
            } else {
                applyForeground()
            }
        }

        if let palette {
            self.applyPalette(palette, animated: animated)
        } else if image == nil {
            self.applyPalette(.defaultAmbient, animated: animated)
        }
    }

    private func applyPalette(_ palette: KyoMusicArtworkPalette, animated: Bool) {
        self.flowLayer.setPalette(palette, animated: animated && !UIAccessibility.isReduceMotionEnabled)
        let top = palette.flowColors.first ?? palette.baseColor
        let bottom = palette.baseColor
        self.reducedTransparencyLayer.colors = [top.cgColor, bottom.cgColor]
        self.updateBackdropMotion()
    }

    // MARK: - Mode Switching (Artwork <-> Lyrics)

    private func setLyricsVisible(_ visible: Bool, animated: Bool) {
        guard visible != self.isLyricsVisible else { return }
        self.isLyricsVisible = visible
        self.updateLyricsButtonAppearance()
        self.applyModeVisibility(animated: animated)
    }

    private func updateLyricsButtonAppearance() {
        let symbolName = self.isLyricsVisible ? "quote.bubble.fill" : "quote.bubble"
        let config = UIImage.SymbolConfiguration(pointSize: 18.0, weight: .semibold)
        self.lyricsToggleButton.setImage(UIImage(systemName: symbolName, withConfiguration: config), for: .normal)
        self.lyricsToggleButton.backgroundColor = self.isLyricsVisible ? UIColor.white.withAlphaComponent(0.24) : .clear
        self.lyricsToggleButton.tintColor = self.isLyricsVisible ? .white : UIColor.white.withAlphaComponent(0.68)
    }

    private func applyModeVisibility(animated: Bool) {
        let showLyrics = self.isLyricsVisible
        if showLyrics {
            self.lyricsHeaderContainer.isHidden = false
            self.lyricsView.isHidden = false
        } else {
            self.artworkShadowView.isHidden = false
            self.titleLabel.isHidden = false
            self.artistButton.isHidden = false
            self.moreButton.isHidden = false
            self.saveButton.isHidden = self.state?.savedMusic == nil
            self.volumeView.isHidden = false
        }

        let applyLayoutAndAlpha = {
            self.setNeedsLayout()
            self.layoutIfNeeded()
            self.artworkShadowView.alpha = showLyrics ? 0.0 : 1.0
            self.titleLabel.alpha = showLyrics ? 0.0 : 1.0
            self.artistButton.alpha = showLyrics ? 0.0 : 1.0
            self.saveButton.alpha = showLyrics ? 0.0 : 1.0
            self.moreButton.alpha = showLyrics ? 0.0 : 1.0
            self.volumeView.alpha = showLyrics ? 0.0 : 1.0

            self.lyricsHeaderContainer.alpha = showLyrics ? 1.0 : 0.0
            self.lyricsView.alpha = showLyrics ? 1.0 : 0.0
        }

        let finish = {
            self.artworkShadowView.isHidden = showLyrics
            self.titleLabel.isHidden = showLyrics
            self.artistButton.isHidden = showLyrics
            self.moreButton.isHidden = showLyrics
            self.saveButton.isHidden = showLyrics || self.state?.savedMusic == nil
            self.volumeView.isHidden = showLyrics

            self.lyricsHeaderContainer.isHidden = !showLyrics
            self.lyricsView.isHidden = !showLyrics
            self.lyricsView.isPausedForTransition = false
        }

        if animated && !UIAccessibility.isReduceMotionEnabled {
            self.lyricsView.isPausedForTransition = true
            UIView.animate(
                withDuration: 0.36,
                delay: 0.0,
                usingSpringWithDamping: 0.88,
                initialSpringVelocity: 0.2,
                options: [.beginFromCurrentState, .allowUserInteraction],
                animations: applyLayoutAndAlpha,
                completion: { _ in finish() }
            )
        } else {
            applyLayoutAndAlpha()
            finish()
        }
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        let bounds = self.bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.reducedTransparencyLayer.frame = bounds
        self.flowLayer.frame = bounds
        CATransaction.commit()
        self.contentContainer.frame = bounds

        let topSafe = self.safeInsets.top
        let bottomSafe = max(self.safeInsets.bottom, 16.0)
        let horizontalInset: CGFloat = 26.0
        let contentWidth = max(120.0, bounds.width - horizontalInset * 2.0)

        let grabberWidth: CGFloat = 36.0
        let grabberHeight: CGFloat = 5.0
        self.grabberView.frame = CGRect(
            x: (bounds.width - grabberWidth) * 0.5,
            y: topSafe + 8.0,
            width: grabberWidth,
            height: grabberHeight
        )

        let scrubberHeight: CGFloat = 42.0
        let transportHeight: CGFloat = self.isLyricsVisible ? 64.0 : 70.0
        let volumeHeight: CGFloat = self.isLyricsVisible ? 0.0 : 30.0
        let utilityHeight: CGFloat = 44.0

        // Compact lyrics header layout
        let headerY = self.grabberView.frame.maxY + 14.0
        let headerHeight: CGFloat = 52.0
        self.lyricsHeaderContainer.frame = CGRect(x: horizontalInset, y: headerY, width: contentWidth, height: headerHeight)
        let miniSide: CGFloat = 48.0
        self.miniArtworkCard.frame = CGRect(x: 0.0, y: (headerHeight - miniSide) * 0.5, width: miniSide, height: miniSide)
        self.miniArtworkImageView.frame = self.miniArtworkCard.bounds
        self.miniArtworkPlaceholder.frame = self.miniArtworkCard.bounds.insetBy(dx: 12.0, dy: 12.0)

        let miniPillSize: CGFloat = 30.0
        self.miniMoreButton.frame = CGRect(x: contentWidth - miniPillSize, y: (headerHeight - miniPillSize) * 0.5, width: miniPillSize, height: miniPillSize)
        let miniTextLeft = self.miniArtworkCard.frame.maxX + 12.0
        let miniTextWidth = max(40.0, self.miniMoreButton.frame.minX - 10.0 - miniTextLeft)
        self.miniTitleLabel.frame = CGRect(x: miniTextLeft, y: 6.0, width: miniTextWidth, height: 20.0)
        self.miniArtistLabel.frame = CGRect(x: miniTextLeft, y: 27.0, width: miniTextWidth, height: 18.0)

        if self.isLyricsVisible {
            let utilityY = bounds.height - bottomSafe - utilityHeight
            let transportY = utilityY - 12.0 - transportHeight
            let scrubberY = transportY - 14.0 - scrubberHeight
            let lyricsTop = self.lyricsHeaderContainer.frame.maxY + 8.0
            let lyricsHeight = max(80.0, scrubberY - 8.0 - lyricsTop)
            self.lyricsView.frame = CGRect(x: 0.0, y: lyricsTop, width: bounds.width, height: lyricsHeight)
            self.layoutBottomControls(
                bounds: bounds,
                horizontalInset: horizontalInset,
                contentWidth: contentWidth,
                scrubberY: scrubberY,
                scrubberHeight: scrubberHeight,
                transportY: transportY,
                transportHeight: transportHeight,
                volumeY: transportY + transportHeight,
                volumeHeight: volumeHeight,
                utilityY: utilityY,
                utilityHeight: utilityHeight
            )
            return
        }

        // Artwork mode layout
        let metadataHeight: CGFloat = 52.0
        let bottomBlockHeight = utilityHeight + 14.0 + volumeHeight + 22.0 + transportHeight + 22.0 + scrubberHeight + 18.0 + metadataHeight
        let availableTop = self.grabberView.frame.maxY + 18.0
        let availableForArtwork = bounds.height - bottomSafe - bottomBlockHeight - availableTop - 22.0
        let artworkSide = max(120.0, min(contentWidth, availableForArtwork, 400.0))

        let totalGroupHeight = artworkSide + 26.0 + bottomBlockHeight
        let extraSpace = max(0.0, (bounds.height - bottomSafe - availableTop) - totalGroupHeight)
        let artworkY = availableTop + floor(extraSpace * 0.34)

        self.artworkShadowView.bounds = CGRect(origin: .zero, size: CGSize(width: artworkSide, height: artworkSide))
        self.artworkShadowView.center = CGPoint(x: bounds.midX, y: artworkY + artworkSide * 0.5)
        self.artworkShadowView.layer.shadowPath = UIBezierPath(roundedRect: self.artworkShadowView.bounds, cornerRadius: 12.0).cgPath
        self.artworkCardView.frame = self.artworkShadowView.bounds
        self.artworkImageView.frame = self.artworkCardView.bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.artworkPlaceholderGradient.frame = self.artworkCardView.bounds
        CATransaction.commit()
        self.artworkPlaceholderIcon.frame = self.artworkCardView.bounds.insetBy(dx: artworkSide * 0.30, dy: artworkSide * 0.30)

        let metadataY = artworkY + artworkSide + 26.0 + floor(extraSpace * 0.24)
        let pillSize: CGFloat = 30.0
        self.moreButton.frame = CGRect(x: horizontalInset + contentWidth - pillSize, y: metadataY + 11.0, width: pillSize, height: pillSize)
        self.saveButton.frame = CGRect(x: self.moreButton.frame.minX - 10.0 - pillSize, y: metadataY + 11.0, width: pillSize, height: pillSize)

        let textRightEdge = (self.saveButton.isHidden ? self.moreButton.frame.minX : self.saveButton.frame.minX) - 12.0
        let textMaxWidth = max(40.0, textRightEdge - horizontalInset)
        let titleSize = self.titleLabel.sizeThatFits(CGSize(width: textMaxWidth, height: 28.0))
        self.titleLabel.bounds = CGRect(origin: .zero, size: CGSize(width: min(textMaxWidth, titleSize.width), height: ceil(titleSize.height)))
        self.titleLabel.layer.position = CGPoint(x: horizontalInset, y: metadataY)

        let artistSize = self.artistButton.sizeThatFits(CGSize(width: textMaxWidth, height: 25.0))
        self.artistButton.bounds = CGRect(origin: .zero, size: CGSize(width: min(textMaxWidth, artistSize.width), height: max(24.0, ceil(artistSize.height))))
        self.artistButton.layer.position = CGPoint(x: horizontalInset, y: metadataY + 26.0)

        let scrubberY = metadataY + metadataHeight + 18.0
        let transportY = scrubberY + scrubberHeight + 22.0
        let volumeY = transportY + transportHeight + 22.0
        let utilityY = min(bounds.height - bottomSafe - utilityHeight, volumeY + volumeHeight + 14.0)

        self.layoutBottomControls(
            bounds: bounds,
            horizontalInset: horizontalInset,
            contentWidth: contentWidth,
            scrubberY: scrubberY,
            scrubberHeight: scrubberHeight,
            transportY: transportY,
            transportHeight: transportHeight,
            volumeY: volumeY,
            volumeHeight: volumeHeight,
            utilityY: utilityY,
            utilityHeight: utilityHeight
        )
    }

    private func layoutBottomControls(
        bounds: CGRect,
        horizontalInset: CGFloat,
        contentWidth: CGFloat,
        scrubberY: CGFloat,
        scrubberHeight: CGFloat,
        transportY: CGFloat,
        transportHeight: CGFloat,
        volumeY: CGFloat,
        volumeHeight: CGFloat,
        utilityY: CGFloat,
        utilityHeight: CGFloat
    ) {
        self.scrubberView.frame = CGRect(x: horizontalInset, y: scrubberY, width: contentWidth, height: scrubberHeight)

        let playSize: CGFloat = 66.0
        let sideSize: CGFloat = 54.0
        let transportSpacing = min(44.0, max(24.0, (contentWidth - playSize - sideSize * 2.0) * 0.42))
        self.playPauseButton.frame = CGRect(x: (bounds.width - playSize) * 0.5, y: transportY + (transportHeight - playSize) * 0.5, width: playSize, height: playSize)
        self.previousButton.frame = CGRect(x: self.playPauseButton.frame.minX - transportSpacing - sideSize, y: transportY + (transportHeight - sideSize) * 0.5, width: sideSize, height: sideSize)
        self.nextButton.frame = CGRect(x: self.playPauseButton.frame.maxX + transportSpacing, y: transportY + (transportHeight - sideSize) * 0.5, width: sideSize, height: sideSize)

        self.volumeView.frame = CGRect(x: horizontalInset, y: volumeY, width: contentWidth, height: max(0.0, volumeHeight))

        var utilityViews: [UIView] = []
        if self.state?.lyricsEnabled ?? true {
            utilityViews.append(self.lyricsToggleButton)
        }
        utilityViews.append(self.airPlayContainer)
        utilityViews.append(self.queueButton)

        let slotWidth = contentWidth / CGFloat(max(1, utilityViews.count))
        let buttonSide: CGFloat = 44.0
        for (index, view) in utilityViews.enumerated() {
            let centerX = horizontalInset + slotWidth * (CGFloat(index) + 0.5)
            view.frame = CGRect(x: centerX - buttonSide * 0.5, y: utilityY + (utilityHeight - buttonSide) * 0.5, width: buttonSide, height: buttonSide)
        }
        self.routePickerView.frame = self.airPlayContainer.bounds
    }

    // MARK: - Playback Visuals

    private func updatePlayPauseIcon(isPlaying: Bool, animated: Bool) {
        if self.lastIsPlayingIcon == isPlaying {
            return
        }
        self.lastIsPlayingIcon = isPlaying
        let name = isPlaying ? "pause.fill" : "play.fill"
        let config = UIImage.SymbolConfiguration(pointSize: 34.0, weight: .bold)
        let image = UIImage(systemName: name, withConfiguration: config)
        let apply = {
            self.playPauseButton.setImage(image, for: .normal)
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.transition(with: self.playPauseButton, duration: 0.18, options: [.transitionCrossDissolve, .allowUserInteraction], animations: apply)
        } else {
            apply()
        }
    }

    private func updateArtworkScale(isPlaying: Bool, animated: Bool) {
        if self.isArtworkExpanded == isPlaying {
            return
        }
        self.isArtworkExpanded = isPlaying
        let scale: CGFloat = isPlaying ? 1.0 : 0.82
        let apply = {
            self.artworkShadowView.transform = CGAffineTransform(scaleX: scale, y: scale)
            self.artworkShadowView.layer.shadowOpacity = isPlaying ? 0.46 : 0.22
            self.artworkShadowView.layer.shadowRadius = isPlaying ? 28.0 : 12.0
            self.artworkShadowView.layer.shadowOffset = isPlaying ? CGSize(width: 0.0, height: 18.0) : CGSize(width: 0.0, height: 8.0)
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.52, delay: 0.0, usingSpringWithDamping: 0.74, initialSpringVelocity: 0.22, options: [.beginFromCurrentState, .allowUserInteraction], animations: apply)
        } else {
            apply()
        }
    }

    private func updateReduceTransparencyState() {
        let reduced = UIAccessibility.isReduceTransparencyEnabled
        self.flowLayer.isHidden = reduced
        self.reducedTransparencyLayer.isHidden = !reduced
    }

    private func updateBackdropMotion() {
        let shouldMove = self.window != nil
            && self.isAppActive
            && self.state?.isPlaying == true
            && !UIAccessibility.isReduceMotionEnabled
            && !UIAccessibility.isReduceTransparencyEnabled
            && !ProcessInfo.processInfo.isLowPowerModeEnabled
        self.flowLayer.isMoving = shouldMove
    }

    private func interpolatedTime(for state: KyoAppleMusicPlayerState) -> Double {
        guard state.duration > 0.0 else { return 0.0 }
        if state.isPlaying && !state.isBuffering && state.generationTimestamp > 0.0 {
            let elapsed = max(0.0, CACurrentMediaTime() - state.generationTimestamp) * state.baseRate
            return max(0.0, min(state.duration, state.timestamp + elapsed))
        }
        return max(0.0, min(state.duration, state.timestamp))
    }

    private func updateDisplayLink() {
        let shouldRun = self.window != nil && self.isAppActive && self.state?.isPlaying == true && self.state?.isBuffering == false && !self.scrubberView.isScrubbing
        if shouldRun {
            if self.displayLink == nil {
                let proxy = KyoDisplayLinkProxy(target: self)
                let link = CADisplayLink(target: proxy, selector: #selector(KyoDisplayLinkProxy.tick))
                if #available(iOS 15.0, *) {
                    link.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 20)
                }
                link.add(to: .main, forMode: .common)
                self.displayLink = link
            }
            self.displayLink?.isPaused = false
        } else {
            self.displayLink?.isPaused = true
        }
    }

    fileprivate func handleDisplayLinkTick() {
        guard let state = self.state, !self.scrubberView.isScrubbing else { return }
        if self.pendingSeekTime != nil, CACurrentMediaTime() < self.pendingSeekDeadline {
            return
        }
        self.pendingSeekTime = nil
        let now = self.interpolatedTime(for: state)
        self.scrubberView.update(currentTime: now, duration: state.duration, accessibilityLabel: state.strings.playbackPosition)
        self.lyricsView.updatePlayback(positionMs: now * 1000.0, isPlaying: state.isPlaying && !state.isBuffering)
    }

    // MARK: - Gestures

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if gestureRecognizer === self.dismissPan {
            var current: UIView? = touch.view
            while let view = current, view !== self {
                if view is KyoAppleMusicScrubberView || view is KyoAppleMusicVolumeView || view is UISlider || view is AVRoutePickerView || view is KyoKaraokeLyricsView {
                    return false
                }
                current = view.superview
            }
        }
        return true
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === self.dismissPan, let pan = gestureRecognizer as? UIPanGestureRecognizer {
            let velocity = pan.velocity(in: self)
            return velocity.y > abs(velocity.x) * 1.15 && velocity.y > 0.0
        }
        return true
    }

    @objc private func handleDismissPan(_ recognizer: UIPanGestureRecognizer) {
        let translationY = max(0.0, recognizer.translation(in: self).y)
        let velocityY = recognizer.velocity(in: self).y
        switch recognizer.state {
        case .began:
            self.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        case .changed:
            self.transform = CGAffineTransform(translationX: 0.0, y: translationY)
            self.layer.cornerRadius = min(38.0, translationY * 0.38)
            let progress = min(1.0, translationY / max(1.0, self.bounds.height * 0.55))
            self.onDismissProgress?(progress)
        case .ended, .cancelled, .failed:
            if translationY > 110.0 || velocityY > 520.0 {
                self.onDismiss?()
            } else {
                UIView.animate(
                    withDuration: 0.36,
                    delay: 0.0,
                    usingSpringWithDamping: 0.84,
                    initialSpringVelocity: 0.3,
                    options: [.beginFromCurrentState, .allowUserInteraction],
                    animations: {
                        self.transform = .identity
                        self.layer.cornerRadius = 0.0
                        self.onDismissProgress?(0.0)
                    }
                )
            }
        default:
            break
        }
    }

    // MARK: - Actions

    @objc private func handleDismissTap() {
        self.haptic.impactOccurred()
        self.onDismiss?()
    }

    @objc private func handlePlayPauseTap() {
        self.haptic.impactOccurred()
        self.onTogglePlayPause?()
    }

    @objc private func handlePreviousTap() {
        self.haptic.impactOccurred()
        self.onPrevious?()
    }

    @objc private func handleNextTap() {
        self.haptic.impactOccurred()
        self.onNext?()
    }

    @objc private func handleLyricsToggleTap() {
        self.haptic.impactOccurred()
        self.setLyricsVisible(!self.isLyricsVisible, animated: true)
    }

    @objc private func handleCloseLyricsTap() {
        self.haptic.impactOccurred()
        self.setLyricsVisible(false, animated: true)
    }

    @objc private func handleQueueTap() {
        self.haptic.impactOccurred()
        self.onToggleQueue?()
    }

    @objc private func handleSaveTap() {
        self.haptic.impactOccurred()
        self.onToggleSaved?()
    }

    @objc private func handleMoreTap() {
        self.haptic.impactOccurred()
        self.onMoreTapped?(self.moreButton)
    }

    @objc private func handleMiniMoreTap() {
        self.haptic.impactOccurred()
        self.onMoreTapped?(self.miniMoreButton)
    }

    @objc private func handleArtistTap() {
        guard let performer = self.state?.performer, !performer.isEmpty else { return }
        self.haptic.impactOccurred()
        self.onArtistTapped?(performer)
    }

    @objc private func handleAppDidBecomeActive() {
        self.isAppActive = true
        self.updateDisplayLink()
        self.updateBackdropMotion()
    }

    @objc private func handleAppDidEnterBackground() {
        self.isAppActive = false
        self.updateDisplayLink()
        self.flowLayer.isMoving = false
    }

    @objc private func handleAccessibilityChanged() {
        self.updateReduceTransparencyState()
        self.updateBackdropMotion()
    }
}
