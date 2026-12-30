import AVFoundation
import AVKit
import UIKit
import Display

// Uses only the supplied local playback asset and Apple's route picker.
final class KyoLocalAirPlayController: ViewController {
    private let nativeController = AVPlayerViewController()
    private let doneButton = UIButton(type: .system)
    private let player: AVPlayer
    private let doneTitle: String
    private var didAutoPlay = false

    init(asset: AVAsset, startTime: Double, doneTitle: String) {
        self.doneTitle = doneTitle
        self.player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        super.init(navigationBarPresentationData: nil)
        self.navigationPresentation = .flatModal
        self.player.allowsExternalPlayback = true
        self.nativeController.player = self.player
        self.nativeController.allowsPictureInPicturePlayback = false
        if startTime.isFinite && startTime > 0.0 {
            self.player.seek(to: CMTime(seconds: startTime, preferredTimescale: 600))
        }
    }

    required init(coder: NSCoder) {
        preconditionFailure()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = .black
        self.addChild(self.nativeController)
        self.view.addSubview(self.nativeController.view)
        self.nativeController.didMove(toParent: self)
        self.doneButton.setTitle(self.doneTitle, for: .normal)
        self.doneButton.tintColor = .white
        self.doneButton.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        self.doneButton.layer.cornerRadius = 12.0
        self.doneButton.addTarget(self, action: #selector(self.finish), for: .touchUpInside)
        self.view.addSubview(self.doneButton)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !self.didAutoPlay {
            self.didAutoPlay = true
            self.player.play()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        self.player.pause()
        super.viewWillDisappear(animated)
    }

    override func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        transition.updateFrame(view: self.nativeController.view, frame: CGRect(origin: .zero, size: layout.size))
        self.doneButton.sizeToFit()
        let buttonWidth = max(62.0, min(layout.size.width - layout.safeInsets.left - layout.safeInsets.right - 24.0, ceil(self.doneButton.bounds.width) + 24.0))
        let buttonX = self.view.effectiveUserInterfaceLayoutDirection == .rightToLeft
            ? layout.safeInsets.left + 12.0
            : layout.size.width - layout.safeInsets.right - buttonWidth - 12.0
        transition.updateFrame(view: self.doneButton, frame: CGRect(x: buttonX, y: max(layout.safeInsets.top, layout.statusBarHeight ?? 0.0) + 10.0, width: buttonWidth, height: 44.0))
    }

    @objc private func finish() {
        self.player.pause()
        self.dismiss()
    }
}
