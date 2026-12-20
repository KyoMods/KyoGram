import AVFoundation
import AVKit
import UIKit
import Display

// Uses only the supplied local playback asset and Apple's route picker.
final class AstroLocalAirPlayController: ViewController {
    private let nativeController = AVPlayerViewController()
    private let doneButton = UIButton(type: .system)
    private let player: AVPlayer
    private let doneTitle: String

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
        self.player.play()
    }

    override func viewWillDisappear(_ animated: Bool) {
        self.player.pause()
        super.viewWillDisappear(animated)
    }

    override func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        transition.updateFrame(view: self.nativeController.view, frame: CGRect(origin: .zero, size: layout.size))
        transition.updateFrame(view: self.doneButton, frame: CGRect(x: layout.size.width - layout.safeInsets.right - 74.0, y: max(layout.safeInsets.top, layout.statusBarHeight ?? 0.0) + 10.0, width: 62.0, height: 44.0))
    }

    @objc private func finish() {
        self.player.pause()
        self.dismiss()
    }
}
