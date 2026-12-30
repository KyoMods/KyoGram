import Foundation
import UIKit
import AVKit
import MediaPlayer
import TelegramUIPreferences

// KYOGRAM: Native Apple Music style Now Playing player view.

struct KyoAppleMusicPlayerStrings: Equatable {
    var unknownTrack: String
    var unknownArtist: String
    var queue: String
    var nowPlaying: String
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
}

struct KyoAppleMusicPlayerState: Equatable {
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

    private let idleBarHeight: CGFloat = 7.0
    private let activeBarHeight: CGFloat = 13.0
    private var dragStartX: CGFloat = 0.0
    private var dragStartProgress: CGFloat = 0.0
    private let feedback = UIImpactFeedbackGenerator(style: .light)

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isMultipleTouchEnabled = false
        self.backgroundColor = .clear

        self.trackBackground.backgroundColor = UIColor.white.withAlphaComponent(0.24)
        self.trackBackground.layer.cornerCurve = .continuous
        self.trackBackground.clipsToBounds = true
        self.trackBackground.isUserInteractionEnabled = false
        self.addSubview(self.trackBackground)

        self.trackBuffer.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        self.trackBuffer.layer.cornerCurve = .continuous
        self.trackBuffer.isUserInteractionEnabled = false
        self.trackBackground.addSubview(self.trackBuffer)

        self.trackFill.backgroundColor = UIColor.white.withAlphaComponent(0.94)
        self.trackFill.layer.cornerCurve = .continuous
        self.trackFill.isUserInteractionEnabled = false
        self.trackBackground.addSubview(self.trackFill)

        // Anchor each timestamp at its pinned edge so digit-width changes never stretch glyphs.
        self.elapsedLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .semibold)
        self.elapsedLabel.textColor = UIColor.white.withAlphaComponent(0.68)
        self.elapsedLabel.layer.anchorPoint = CGPoint(x: 0.0, y: 0.0)
        self.elapsedLabel.isUserInteractionEnabled = false
        self.addSubview(self.elapsedLabel)

        self.remainingLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12.0, weight: .semibold)
        self.remainingLabel.textColor = UIColor.white.withAlphaComponent(0.68)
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
        let barY = 14.0 - barHeight * 0.5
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
        let labelY: CGFloat = 29.0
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
            self.elapsedLabel.alpha = expanded ? 1.0 : 0.9
            self.remainingLabel.alpha = expanded ? 1.0 : 0.9
            self.trackFill.backgroundColor = expanded ? UIColor.white : UIColor.white.withAlphaComponent(0.94)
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
    private let trackHeight: CGFloat = 7.0

    override init(frame: CGRect) {
        super.init(frame: frame)

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 12.5, weight: .semibold)
        self.minIcon.image = UIImage(systemName: "speaker.fill", withConfiguration: symbolConfig)
        self.minIcon.tintColor = UIColor.white.withAlphaComponent(0.62)
        self.minIcon.contentMode = .scaleAspectFit
        self.addSubview(self.minIcon)

        self.maxIcon.image = UIImage(systemName: "speaker.wave.3.fill", withConfiguration: symbolConfig)
        self.maxIcon.tintColor = UIColor.white.withAlphaComponent(0.62)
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
        let iconSize: CGFloat = 18.0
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
                // Hide the legacy route button without referencing the deprecated showsRouteButton property.
                button.isHidden = true
                button.isUserInteractionEnabled = false
            }
        }
        guard let slider = foundSlider, !self.configuredSlider else { return }
        self.configuredSlider = true
        slider.setMinimumTrackImage(self.makeCapsuleTrack(color: UIColor.white.withAlphaComponent(0.92)), for: .normal)
        slider.setMaximumTrackImage(self.makeCapsuleTrack(color: UIColor.white.withAlphaComponent(0.24)), for: .normal)
        slider.setThumbImage(self.makeClearThumb(), for: .normal)
        slider.setThumbImage(self.makeClearThumb(), for: .highlighted)
    }

    private func makeCapsuleTrack(color: UIColor) -> UIImage? {
        let size = CGSize(width: 24.0, height: self.trackHeight)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let path = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: self.trackHeight * 0.5)
            color.setFill()
            path.fill()
            _ = context
        }
        return image.resizableImage(withCapInsets: UIEdgeInsets(top: 0.0, left: self.trackHeight * 0.5, bottom: 0.0, right: self.trackHeight * 0.5), resizingMode: .stretch)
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
            UIView.animate(withDuration: 0.16, delay: 0.0, options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut], animations: animate)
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
    var onTogglePlayPause: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onNext: (() -> Void)?
    var onSeek: ((Double) -> Void)?
    var onToggleShuffle: (() -> Void)?
    var onCycleRepeat: (() -> Void)?
    var onToggleQueue: (() -> Void)?
    var onToggleSaved: (() -> Void)?
    var onMoreTapped: ((UIView) -> Void)?
    var onArtistTapped: ((String) -> Void)?

    private let fallbackGradientLayer = CAGradientLayer()
    private let backdropContainer = UIView()
    private let backdropArtworkA = UIImageView()
    private let backdropArtworkB = UIImageView()
    private let backdropBlurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterialDark))
    private let backdropScrimLayer = CAGradientLayer()
    private var showingBackdropA = true

    private let contentContainer = UIView()
    private let grabberView = UIView()

    private let artworkShadowView = UIView()
    private let artworkCardView = UIView()
    private let artworkImageView = UIImageView()
    private let artworkPlaceholder = UIImageView()

    private let titleLabel = UILabel()
    private let artistButton = KyoPressScaleButton(type: .system)
    private let saveButton = KyoPressScaleButton(type: .system)
    private let moreButton = KyoPressScaleButton(type: .system)

    private let scrubberView = KyoAppleMusicScrubberView()

    private let previousButton = KyoPressScaleButton(type: .system)
    private let playPauseButton = KyoPressScaleButton(type: .system)
    private let nextButton = KyoPressScaleButton(type: .system)

    private let volumeView = KyoAppleMusicVolumeView()

    private let shuffleButton = KyoPressScaleButton(type: .system)
    private let repeatButton = KyoPressScaleButton(type: .system)
    private let airPlayContainer = UIView()
    private let routePickerView = AVRoutePickerView()
    private let queueButton = KyoPressScaleButton(type: .system)

    private let haptic = UIImpactFeedbackGenerator(style: .light)
    private var dismissPan: UIPanGestureRecognizer?

    private var state: KyoAppleMusicPlayerState?
    private var currentArtwork: UIImage?
    private var currentArtworkColor = UIColor(red: 0.14, green: 0.14, blue: 0.18, alpha: 1.0)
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
        self.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1.0)

        self.fallbackGradientLayer.startPoint = CGPoint(x: 0.2, y: 0.0)
        self.fallbackGradientLayer.endPoint = CGPoint(x: 0.8, y: 1.0)
        self.layer.addSublayer(self.fallbackGradientLayer)

        self.backdropContainer.clipsToBounds = true
        self.backdropContainer.isUserInteractionEnabled = false
        self.addSubview(self.backdropContainer)

        for view in [self.backdropArtworkA, self.backdropArtworkB] {
            view.contentMode = .scaleAspectFill
            view.clipsToBounds = true
            view.alpha = 0.0
            self.backdropContainer.addSubview(view)
        }

        self.backdropBlurView.isUserInteractionEnabled = false
        self.backdropContainer.addSubview(self.backdropBlurView)

        self.backdropScrimLayer.colors = [
            UIColor.black.withAlphaComponent(0.28).cgColor,
            UIColor.black.withAlphaComponent(0.16).cgColor,
            UIColor.black.withAlphaComponent(0.42).cgColor
        ]
        self.backdropScrimLayer.locations = [0.0, 0.45, 1.0]
        self.backdropContainer.layer.addSublayer(self.backdropScrimLayer)

        self.contentContainer.backgroundColor = .clear
        self.addSubview(self.contentContainer)

        self.grabberView.backgroundColor = UIColor.white.withAlphaComponent(0.44)
        self.grabberView.layer.cornerRadius = 2.5
        self.grabberView.layer.cornerCurve = .continuous
        let grabberTap = UITapGestureRecognizer(target: self, action: #selector(self.handleDismissTap))
        self.grabberView.addGestureRecognizer(grabberTap)
        self.contentContainer.addSubview(self.grabberView)

        self.artworkShadowView.backgroundColor = .clear
        self.artworkShadowView.layer.shadowColor = UIColor.black.cgColor
        self.artworkShadowView.layer.shadowOpacity = 0.42
        self.artworkShadowView.layer.shadowRadius = 24.0
        self.artworkShadowView.layer.shadowOffset = CGSize(width: 0.0, height: 18.0)
        self.contentContainer.addSubview(self.artworkShadowView)

        self.artworkCardView.backgroundColor = UIColor.white.withAlphaComponent(0.10)
        self.artworkCardView.layer.cornerRadius = 14.0
        self.artworkCardView.layer.cornerCurve = .continuous
        self.artworkCardView.clipsToBounds = true
        self.artworkShadowView.addSubview(self.artworkCardView)

        let noteConfig = UIImage.SymbolConfiguration(pointSize: 72.0, weight: .regular)
        self.artworkPlaceholder.image = UIImage(systemName: "music.note", withConfiguration: noteConfig)
        self.artworkPlaceholder.tintColor = UIColor.white.withAlphaComponent(0.42)
        self.artworkPlaceholder.contentMode = .scaleAspectFit
        self.artworkCardView.addSubview(self.artworkPlaceholder)

        self.artworkImageView.contentMode = .scaleAspectFill
        self.artworkImageView.clipsToBounds = true
        self.artworkImageView.alpha = 0.0
        self.artworkCardView.addSubview(self.artworkImageView)

        self.titleLabel.font = UIFont.systemFont(ofSize: 22.0, weight: .bold)
        self.titleLabel.textColor = .white
        self.titleLabel.numberOfLines = 1
        self.titleLabel.lineBreakMode = .byTruncatingTail
        self.titleLabel.layer.anchorPoint = CGPoint(x: 0.0, y: 0.0)
        self.contentContainer.addSubview(self.titleLabel)

        self.artistButton.pressScale = 0.96
        self.artistButton.contentHorizontalAlignment = .leading
        self.artistButton.titleLabel?.font = UIFont.systemFont(ofSize: 18.0, weight: .regular)
        self.artistButton.titleLabel?.lineBreakMode = .byTruncatingTail
        self.artistButton.setTitleColor(UIColor.white.withAlphaComponent(0.72), for: .normal)
        self.artistButton.layer.anchorPoint = CGPoint(x: 0.0, y: 0.0)
        self.artistButton.addTarget(self, action: #selector(self.handleArtistTap), for: .touchUpInside)
        self.contentContainer.addSubview(self.artistButton)

        for button in [self.saveButton, self.moreButton] {
            button.backgroundColor = UIColor.white.withAlphaComponent(0.16)
            button.tintColor = .white
            button.layer.cornerRadius = 16.0
            button.layer.cornerCurve = .continuous
            button.pressScale = 0.88
            self.contentContainer.addSubview(button)
        }
        self.saveButton.addTarget(self, action: #selector(self.handleSaveTap), for: .touchUpInside)
        self.moreButton.setImage(UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15.0, weight: .bold)), for: .normal)
        self.moreButton.addTarget(self, action: #selector(self.handleMoreTap), for: .touchUpInside)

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

        let sideTransportConfig = UIImage.SymbolConfiguration(pointSize: 28.0, weight: .semibold)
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

        let utilConfig = UIImage.SymbolConfiguration(pointSize: 17.5, weight: .semibold)
        self.shuffleButton.setImage(UIImage(systemName: "shuffle", withConfiguration: utilConfig), for: .normal)
        self.repeatButton.setImage(UIImage(systemName: "repeat", withConfiguration: utilConfig), for: .normal)
        self.queueButton.setImage(UIImage(systemName: "list.bullet", withConfiguration: utilConfig), for: .normal)
        for button in [self.shuffleButton, self.repeatButton, self.queueButton] {
            button.layer.cornerRadius = 10.0
            button.layer.cornerCurve = .continuous
            button.pressScale = 0.86
            button.tintColor = UIColor.white.withAlphaComponent(0.68)
            self.contentContainer.addSubview(button)
        }
        self.shuffleButton.addTarget(self, action: #selector(self.handleShuffleTap), for: .touchUpInside)
        self.repeatButton.addTarget(self, action: #selector(self.handleRepeatTap), for: .touchUpInside)
        self.queueButton.addTarget(self, action: #selector(self.handleQueueTap), for: .touchUpInside)

        self.routePickerView.prioritizesVideoDevices = false
        self.routePickerView.tintColor = UIColor.white.withAlphaComponent(0.68)
        self.routePickerView.activeTintColor = .white
        self.airPlayContainer.addSubview(self.routePickerView)
        self.contentContainer.addSubview(self.airPlayContainer)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(self.handleDismissPan(_:)))
        pan.delegate = self
        self.dismissPan = pan
        self.addGestureRecognizer(pan)

        self.updateBackdropColors()
        self.updateReduceTransparencyState()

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

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if self.window == nil {
            self.displayLink?.invalidate()
            self.displayLink = nil
            self.stopBackdropMotion()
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

    func updateState(_ state: KyoAppleMusicPlayerState, animated: Bool) {
        let previousState = self.state
        self.state = state

        let title = (state.title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? state.strings.unknownTrack
        let performer = (state.performer?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? state.strings.unknownArtist

        if title != self.lastTitleText {
            self.lastTitleText = title
            self.titleLabel.text = title
            self.setNeedsLayout()
        }
        if performer != self.lastArtistText {
            self.lastArtistText = performer
            self.artistButton.setTitle(performer, for: .normal)
            self.artistButton.isEnabled = state.performer != nil && !(state.performer?.isEmpty ?? true)
            self.setNeedsLayout()
        }

        if let saved = state.savedMusic {
            self.saveButton.isHidden = false
            let symbol = saved ? "checkmark" : "plus"
            self.saveButton.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15.0, weight: .bold)), for: .normal)
            self.saveButton.backgroundColor = saved ? UIColor.white.withAlphaComponent(0.28) : UIColor.white.withAlphaComponent(0.16)
            self.saveButton.accessibilityLabel = saved ? state.strings.removeFromProfile : state.strings.addToProfile
        } else {
            self.saveButton.isHidden = true
        }

        self.moreButton.accessibilityLabel = state.strings.moreOptions
        self.previousButton.accessibilityLabel = state.strings.previousTrack
        self.nextButton.accessibilityLabel = state.strings.nextTrack
        self.playPauseButton.accessibilityLabel = state.isPlaying ? state.strings.pause : state.strings.play
        self.shuffleButton.accessibilityLabel = state.strings.shuffle
        self.repeatButton.accessibilityLabel = state.looping == .item ? state.strings.repeatOne : state.strings.repeatMode
        self.routePickerView.accessibilityLabel = state.strings.airPlay
        self.queueButton.accessibilityLabel = state.strings.queue

        let isShuffle = state.order == .random
        self.shuffleButton.backgroundColor = isShuffle ? UIColor.white.withAlphaComponent(0.24) : .clear
        self.shuffleButton.tintColor = isShuffle ? .white : UIColor.white.withAlphaComponent(0.64)

        let repeatIconName = state.looping == .item ? "repeat.1" : "repeat"
        self.repeatButton.setImage(UIImage(systemName: repeatIconName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17.5, weight: .semibold)), for: .normal)
        let isRepeatActive = state.looping != .none
        self.repeatButton.backgroundColor = isRepeatActive ? UIColor.white.withAlphaComponent(0.24) : .clear
        self.repeatButton.tintColor = isRepeatActive ? .white : UIColor.white.withAlphaComponent(0.64)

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

        if previousState?.isPlaying != state.isPlaying {
            self.updateDisplayLink()
            self.updateBackdropMotion()
        }
    }

    func setArtwork(_ image: UIImage?, animated: Bool = true) {
        if self.currentArtwork === image {
            return
        }
        self.currentArtwork = image

        let applyForeground = {
            self.artworkImageView.image = image
            self.artworkImageView.alpha = image != nil ? 1.0 : 0.0
            self.artworkPlaceholder.alpha = image != nil ? 0.0 : 1.0
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.transition(with: self.artworkCardView, duration: 0.3, options: [.transitionCrossDissolve, .allowUserInteraction], animations: applyForeground)
        } else {
            applyForeground()
        }

        let incoming = self.showingBackdropA ? self.backdropArtworkB : self.backdropArtworkA
        let outgoing = self.showingBackdropA ? self.backdropArtworkA : self.backdropArtworkB
        self.showingBackdropA.toggle()
        incoming.image = image
        let crossfade = {
            incoming.alpha = image != nil ? 0.92 : 0.0
            outgoing.alpha = 0.0
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.5, delay: 0.0, options: [.beginFromCurrentState, .curveEaseInOut], animations: crossfade)
        } else {
            crossfade()
        }

        if let image, let average = Self.averageColor(of: image) {
            self.currentArtworkColor = average
        } else {
            self.currentArtworkColor = UIColor(red: 0.14, green: 0.14, blue: 0.18, alpha: 1.0)
        }
        self.updateBackdropColors()
        self.updateBackdropMotion()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let bounds = self.bounds
        self.fallbackGradientLayer.frame = bounds
        self.backdropContainer.frame = bounds
        self.backdropBlurView.frame = bounds
        self.backdropScrimLayer.frame = bounds
        let backdropOverflow: CGFloat = 140.0
        let backdropFrame = bounds.insetBy(dx: -backdropOverflow, dy: -backdropOverflow)
        self.backdropArtworkA.frame = backdropFrame
        self.backdropArtworkB.frame = backdropFrame
        self.contentContainer.frame = bounds

        let topSafe = self.safeInsets.top
        let bottomSafe = max(self.safeInsets.bottom, 16.0)
        let horizontalInset: CGFloat = 28.0
        let contentWidth = max(120.0, bounds.width - horizontalInset * 2.0)

        let grabberWidth: CGFloat = 36.0
        let grabberHeight: CGFloat = 5.0
        self.grabberView.frame = CGRect(x: (bounds.width - grabberWidth) * 0.5, y: topSafe + 10.0, width: grabberWidth, height: grabberHeight)

        let metadataHeight: CGFloat = 54.0
        let scrubberHeight: CGFloat = 46.0
        let transportHeight: CGFloat = 74.0
        let volumeHeight: CGFloat = 32.0
        let utilityHeight: CGFloat = 46.0

        let bottomBlockHeight = utilityHeight + 12.0 + volumeHeight + 24.0 + transportHeight + 24.0 + scrubberHeight + 18.0 + metadataHeight
        let availableTop = self.grabberView.frame.maxY + 22.0
        let availableForArtwork = bounds.height - bottomSafe - bottomBlockHeight - availableTop - 24.0
        let artworkSide = max(120.0, min(contentWidth, availableForArtwork, 420.0))

        let totalGroupHeight = artworkSide + 28.0 + bottomBlockHeight
        let extraSpace = max(0.0, (bounds.height - bottomSafe - availableTop) - totalGroupHeight)
        let artworkY = availableTop + floor(extraSpace * 0.36)

        self.artworkShadowView.bounds = CGRect(origin: .zero, size: CGSize(width: artworkSide, height: artworkSide))
        self.artworkShadowView.center = CGPoint(x: bounds.midX, y: artworkY + artworkSide * 0.5)
        self.artworkShadowView.layer.shadowPath = UIBezierPath(roundedRect: self.artworkShadowView.bounds, cornerRadius: 14.0).cgPath
        self.artworkCardView.frame = self.artworkShadowView.bounds
        self.artworkImageView.frame = self.artworkCardView.bounds
        self.artworkPlaceholder.frame = self.artworkCardView.bounds.insetBy(dx: artworkSide * 0.25, dy: artworkSide * 0.25)

        let metadataY = artworkY + artworkSide + 28.0 + floor(extraSpace * 0.24)
        let pillSize: CGFloat = 32.0
        self.moreButton.frame = CGRect(x: horizontalInset + contentWidth - pillSize, y: metadataY + 11.0, width: pillSize, height: pillSize)
        self.saveButton.frame = CGRect(x: self.moreButton.frame.minX - 12.0 - pillSize, y: metadataY + 11.0, width: pillSize, height: pillSize)

        let textRightEdge = (self.saveButton.isHidden ? self.moreButton.frame.minX : self.saveButton.frame.minX) - 12.0
        let textMaxWidth = max(40.0, textRightEdge - horizontalInset)
        let titleSize = self.titleLabel.sizeThatFits(CGSize(width: textMaxWidth, height: 30.0))
        self.titleLabel.bounds = CGRect(origin: .zero, size: CGSize(width: min(textMaxWidth, titleSize.width), height: ceil(titleSize.height)))
        self.titleLabel.layer.position = CGPoint(x: horizontalInset, y: metadataY)

        let artistSize = self.artistButton.sizeThatFits(CGSize(width: textMaxWidth, height: 26.0))
        self.artistButton.bounds = CGRect(origin: .zero, size: CGSize(width: min(textMaxWidth, artistSize.width), height: max(24.0, ceil(artistSize.height))))
        self.artistButton.layer.position = CGPoint(x: horizontalInset, y: metadataY + 28.0)

        let scrubberY = metadataY + metadataHeight + 18.0
        self.scrubberView.frame = CGRect(x: horizontalInset, y: scrubberY, width: contentWidth, height: scrubberHeight)

        let transportY = scrubberY + scrubberHeight + 24.0
        let transportSpacing = min(46.0, max(24.0, (contentWidth - 72.0 - 56.0 * 2.0) * 0.45))
        let playSize: CGFloat = 72.0
        let sideSize: CGFloat = 56.0
        self.playPauseButton.frame = CGRect(x: (bounds.width - playSize) * 0.5, y: transportY + (transportHeight - playSize) * 0.5, width: playSize, height: playSize)
        self.previousButton.frame = CGRect(x: self.playPauseButton.frame.minX - transportSpacing - sideSize, y: transportY + (transportHeight - sideSize) * 0.5, width: sideSize, height: sideSize)
        self.nextButton.frame = CGRect(x: self.playPauseButton.frame.maxX + transportSpacing, y: transportY + (transportHeight - sideSize) * 0.5, width: sideSize, height: sideSize)

        let volumeY = transportY + transportHeight + 24.0
        self.volumeView.frame = CGRect(x: horizontalInset, y: volumeY, width: contentWidth, height: volumeHeight)

        let utilityY = min(bounds.height - bottomSafe - utilityHeight, volumeY + volumeHeight + 16.0)
        let utilityButtons: [UIView] = [self.shuffleButton, self.repeatButton, self.airPlayContainer, self.queueButton]
        let slotWidth = contentWidth / CGFloat(utilityButtons.count)
        let buttonSide: CGFloat = 44.0
        for (index, view) in utilityButtons.enumerated() {
            let centerX = horizontalInset + slotWidth * (CGFloat(index) + 0.5)
            view.frame = CGRect(x: centerX - buttonSide * 0.5, y: utilityY + (utilityHeight - buttonSide) * 0.5, width: buttonSide, height: buttonSide)
        }
        self.routePickerView.frame = self.airPlayContainer.bounds
    }

    private func updatePlayPauseIcon(isPlaying: Bool, animated: Bool) {
        if self.lastIsPlayingIcon == isPlaying {
            return
        }
        self.lastIsPlayingIcon = isPlaying
        let name = isPlaying ? "pause.fill" : "play.fill"
        let config = UIImage.SymbolConfiguration(pointSize: 38.0, weight: .bold)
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
        let scale: CGFloat = isPlaying ? 1.0 : 0.78
        let apply = {
            self.artworkShadowView.transform = CGAffineTransform(scaleX: scale, y: scale)
            self.artworkShadowView.layer.shadowOpacity = isPlaying ? 0.44 : 0.24
            self.artworkShadowView.layer.shadowRadius = isPlaying ? 26.0 : 12.0
            self.artworkShadowView.layer.shadowOffset = isPlaying ? CGSize(width: 0.0, height: 18.0) : CGSize(width: 0.0, height: 8.0)
        }
        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.55, delay: 0.0, usingSpringWithDamping: 0.72, initialSpringVelocity: 0.25, options: [.beginFromCurrentState, .allowUserInteraction], animations: apply)
        } else {
            apply()
        }
    }

    private func updateBackdropColors() {
        var hue: CGFloat = 0.0
        var sat: CGFloat = 0.0
        var bri: CGFloat = 0.0
        var alpha: CGFloat = 0.0
        if self.currentArtworkColor.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alpha) {
            let top = UIColor(hue: hue, saturation: min(1.0, sat * 1.12), brightness: max(0.16, min(0.42, bri * 0.52)), alpha: 1.0)
            let bottom = UIColor(hue: (hue + 0.04).truncatingRemainder(dividingBy: 1.0), saturation: min(1.0, sat * 1.18), brightness: max(0.08, min(0.24, bri * 0.28)), alpha: 1.0)
            self.fallbackGradientLayer.colors = [top.cgColor, bottom.cgColor]
        } else {
            self.fallbackGradientLayer.colors = [
                UIColor(red: 0.14, green: 0.14, blue: 0.19, alpha: 1.0).cgColor,
                UIColor(red: 0.06, green: 0.06, blue: 0.09, alpha: 1.0).cgColor
            ]
        }
    }

    private func updateReduceTransparencyState() {
        let reduced = UIAccessibility.isReduceTransparencyEnabled
        self.backdropContainer.isHidden = reduced
    }

    private func shouldAnimateBackdrop() -> Bool {
        guard self.window != nil,
              self.isAppActive,
              self.state?.isPlaying == true,
              self.currentArtwork != nil,
              !UIAccessibility.isReduceMotionEnabled,
              !UIAccessibility.isReduceTransparencyEnabled,
              !ProcessInfo.processInfo.isLowPowerModeEnabled else {
            return false
        }
        return true
    }

    private func updateBackdropMotion() {
        if !self.shouldAnimateBackdrop() {
            self.stopBackdropMotion()
            return
        }
        for (index, view) in [self.backdropArtworkA, self.backdropArtworkB].enumerated() {
            guard view.layer.animation(forKey: "kyoAmbientDrift") == nil else { continue }
            let drift = CAKeyframeAnimation(keyPath: "transform")
            let sign: CGFloat = index == 0 ? 1.0 : -1.0
            let t0 = CATransform3DMakeScale(1.12, 1.12, 1.0)
            var t1 = CATransform3DMakeTranslation(18.0 * sign, -16.0 * sign, 0.0)
            t1 = CATransform3DRotate(t1, 0.035 * sign, 0.0, 0.0, 1.0)
            t1 = CATransform3DScale(t1, 1.18, 1.18, 1.0)
            var t2 = CATransform3DMakeTranslation(-14.0 * sign, 20.0 * sign, 0.0)
            t2 = CATransform3DRotate(t2, -0.025 * sign, 0.0, 0.0, 1.0)
            t2 = CATransform3DScale(t2, 1.15, 1.15, 1.0)
            drift.values = [t0, t1, t2, t0]
            drift.duration = index == 0 ? 18.0 : 23.0
            drift.repeatCount = .infinity
            drift.isRemovedOnCompletion = false
            drift.calculationMode = .cubic
            view.layer.add(drift, forKey: "kyoAmbientDrift")
        }
    }

    private func stopBackdropMotion() {
        self.backdropArtworkA.layer.removeAnimation(forKey: "kyoAmbientDrift")
        self.backdropArtworkB.layer.removeAnimation(forKey: "kyoAmbientDrift")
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
                link.preferredFramesPerSecond = 15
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
        if let pending = self.pendingSeekTime, CACurrentMediaTime() < self.pendingSeekDeadline {
            return
        }
        self.pendingSeekTime = nil
        self.scrubberView.update(currentTime: self.interpolatedTime(for: state), duration: state.duration, accessibilityLabel: state.strings.playbackPosition)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if gestureRecognizer === self.dismissPan {
            var current: UIView? = touch.view
            while let view = current, view !== self {
                if view is KyoAppleMusicScrubberView || view is KyoAppleMusicVolumeView || view is UISlider || view is AVRoutePickerView {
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
        case .changed:
            self.transform = CGAffineTransform(translationX: 0.0, y: translationY)
        case .ended, .cancelled, .failed:
            if translationY > 110.0 || velocityY > 520.0 {
                self.onDismiss?()
            } else {
                UIView.animate(withDuration: 0.35, delay: 0.0, usingSpringWithDamping: 0.82, initialSpringVelocity: 0.3, options: [.beginFromCurrentState, .allowUserInteraction], animations: {
                    self.transform = .identity
                })
            }
        default:
            break
        }
    }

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

    @objc private func handleShuffleTap() {
        self.haptic.impactOccurred()
        self.onToggleShuffle?()
    }

    @objc private func handleRepeatTap() {
        self.haptic.impactOccurred()
        self.onCycleRepeat?()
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
        self.stopBackdropMotion()
    }

    @objc private func handleAccessibilityChanged() {
        self.updateReduceTransparencyState()
        self.updateBackdropMotion()
    }

    private static func averageColor(of image: UIImage) -> UIColor? {
        guard let cgImage = image.cgImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let alpha = CGFloat(pixel[3]) / 255.0
        guard alpha > 0.01 else { return nil }
        return UIColor(
            red: CGFloat(pixel[0]) / 255.0,
            green: CGFloat(pixel[1]) / 255.0,
            blue: CGFloat(pixel[2]) / 255.0,
            alpha: 1.0
        )
    }
}
