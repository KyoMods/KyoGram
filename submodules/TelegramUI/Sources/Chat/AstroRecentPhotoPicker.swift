import Foundation
import UIKit
import PhotosUI
import UniformTypeIdentifiers
import ImageIO
import SwiftSignalKit
import AccountContext
import ChatPresentationInterfaceState
import AttachmentUI
import TelegramCore
import TelegramPresentationData
import AstroSettings

private final class AstroRecentPhotoPermit {
    private let state = Atomic<Bool?>(value: nil)
    private let values = Promise<Bool>()
    private let observation = MetaDisposable()
    var isAllowed: Bool { self.state.with { $0 == true } }
    var changes: Signal<Bool, NoError> { self.values.get() }

    init(_ authorization: Signal<Bool, NoError>) {
        self.observation.set((authorization |> deliverOnMainQueue).startStrict(next: { [weak self] isAllowed in
            guard let self else { return }
            // Once interrupted by an account switch, lock, or backgrounding, this
            // particular selection does not revive on return.
            let allowed = self.state.modify { previous in previous != false && isAllowed } ?? false
            self.values.set(.single(allowed))
        }))
    }

    deinit {
        self.observation.dispose()
    }
}

@available(iOS 15.0, *)
private final class AstroRecentPhotoRequest: NSObject, PHPickerViewControllerDelegate {
    private weak var root: UIViewController?
    private weak var picker: PHPickerViewController?
    private var providerProgress: Progress?
    private var spinner: UIActivityIndicatorView?
    private var completed = false
    private var loading = false
    private var allowed = false
    private let gate = MetaDisposable()
    private let completion: (UIImage?, Bool) -> Void

    init(root: UIViewController, completion: @escaping (UIImage?, Bool) -> Void) {
        self.root = root
        self.completion = completion
    }

    deinit {
        self.gate.dispose()
        self.providerProgress?.cancel()
    }

    func present(authorization: Signal<Bool, NoError>) {
        self.gate.set((authorization |> deliverOnMainQueue).startStrict(next: { [weak self] allowed in
            guard let self, !self.completed else { return }
            self.allowed = allowed
            if !allowed {
                self.finish(image: nil, failed: false)
            } else if self.picker == nil {
                guard let root = self.root, root.presentedViewController == nil,
                      UIApplication.shared.applicationState == .active else {
                    self.finish(image: nil, failed: false)
                    return
                }
                // PHPicker grants access to the chosen item only. It doesn't require
                // broad Photos authorization or access to a local asset identifier.
                var configuration = PHPickerConfiguration()
                configuration.filter = .images
                configuration.selectionLimit = 1
                configuration.preferredAssetRepresentationMode = .current
                let picker = PHPickerViewController(configuration: configuration)
                picker.delegate = self
                picker.isModalInPresentation = true
                self.picker = picker
                root.present(picker, animated: true)
            }
        }))
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        guard !self.completed, self.allowed, self.picker === picker else { return }
        guard let provider = results.first?.itemProvider else {
            self.finish(image: nil, failed: false)
            return
        }
        guard !self.loading else { return }
        guard results.count == 1, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else {
            self.finish(image: nil, failed: true)
            return
        }
        self.loading = true
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.isUserInteractionEnabled = false
        picker.view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: picker.view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: picker.view.centerYAnchor)
        ])
        spinner.startAnimating()
        self.spinner = spinner
        self.providerProgress = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier, completionHandler: { [weak self] url, _ in
            // The provider owns this URL and it is valid only inside this callback.
            // Decode in place with a pixel cap; never copy or enumerate the library.
            let cgImage = url.flatMap { Self.readSelectedImage($0) }
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.completed, self.allowed else { return }
                self.finish(image: cgImage.map { UIImage(cgImage: $0) }, failed: cgImage == nil)
            }
        })
    }

    private static func readSelectedImage(_ url: URL) -> CGImage? {
        guard url.isFileURL,
              let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize,
              AstroRecentPhotoPolicy.accepts(byteCount: size, imageCount: 1) else { return nil }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              AstroRecentPhotoPolicy.accepts(byteCount: size, imageCount: CGImageSourceGetCount(source)) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: AstroRecentPhotoPolicy.maximumPixelSide
        ] as CFDictionary)
    }

    private func finish(image: UIImage?, failed: Bool) {
        guard !self.completed else { return }
        self.completed = true
        self.gate.dispose()
        self.providerProgress?.cancel()
        self.providerProgress = nil
        self.spinner?.removeFromSuperview()
        self.spinner = nil
        if let root = self.root, let picker = self.picker, root.presentedViewController === picker {
            root.dismiss(animated: true, completion: { [self] in
                self.completion(self.allowed ? image : nil, self.allowed && failed)
            })
        } else {
            self.completion(self.allowed ? image : nil, self.allowed && failed)
        }
    }
}

extension ChatControllerImpl {
    var astroCanPickRecentPhoto: Bool {
        let state = self.presentationInterfaceState
        guard let peer = state.renderedPeer?.peer, let peerId = self.chatLocation.peerId,
              peerId.namespace != Namespaces.Peer.SecretChat, !state.peerIsBlocked, !state.isNotAccessible,
              state.editMessageState == nil, !state.isPremiumRequiredForMessaging, state.sendPaidMessageStars == nil,
              state.interfaceState.postSuggestionState == nil, !state.copyProtectionEnabled, !state.myCopyProtectionEnabled,
              state.isGeneralThreadClosed != true, canSendMessagesToChat(state),
              self.audioRecorderValue == nil, self.videoRecorderValue == nil else { return false }
        switch state.subject {
        case nil, .message?: break
        default: return false
        }
        if let channel = peer as? TelegramChannel {
            return channel.hasBannedPermission(.banSendPhotos) == nil
        } else if let group = peer as? TelegramGroup {
            return !group.hasBannedPermission(.banSendPhotos)
        }
        if let user = peer as? TelegramUser {
            return user.botInfo?.flags.contains(.forumManagedByUser) != true
        }
        return false
    }

    @available(iOS 15.0, *)
    func astroPresentRecentPhotoPicker(over attachment: AttachmentController) {
        guard self.astroCanPickRecentPhoto, self.astroRecentPhotoRequest == nil,
              let root = self.viewIfLoaded?.window?.rootViewController, root.presentedViewController == nil,
              self.effectiveNavigationController?.topViewController === self,
              self.attachmentController === attachment, attachment.viewIfLoaded?.window != nil else { return }
        let location = self.chatLocation
        let accountId = self.context.account.id
        let shared = self.context.sharedContext
        let authorization = combineLatest(shared.activeAccountContexts, shared.appLockContext.isPasscodeLocked, shared.applicationBindings.applicationInForeground)
        |> map { accounts, isLocked, isForeground in
            accounts.primary?.account.id == accountId && !isLocked && isForeground
        }
        let permit = AstroRecentPhotoPermit(authorization)
        let request = AstroRecentPhotoRequest(root: root, completion: { [weak self, weak attachment, weak root] image, failed in
            guard let self else { return }
            self.astroRecentPhotoRequest = nil
            guard permit.isAllowed, self.astroCanPickRecentPhoto, self.chatLocation == location,
                  self.effectiveNavigationController?.topViewController === self,
                  let attachment, self.attachmentController === attachment, attachment.viewIfLoaded?.window != nil, let root,
                  self.viewIfLoaded?.window?.rootViewController === root,
                  root.presentedViewController == nil, UIApplication.shared.applicationState == .active else { return }
            if let image {
                attachment.dismiss(animated: true, completion: { [weak self] in
                    guard let self, permit.isAllowed, self.astroCanPickRecentPhoto, self.chatLocation == location,
                          self.effectiveNavigationController?.topViewController === self else { return }
                    self.displayPasteMenu([.image(image)], astroRecentPhotoIsAllowed: { [weak self] in
                        guard let self else { return false }
                        return permit.isAllowed && self.chatLocation == location && self.astroCanPickRecentPhoto
                            && UIApplication.shared.applicationState == .active
                    })
                })
            } else if failed {
                let text = self.presentationData.strings.kyoText("Chat.RecentPhoto.OpenFailed", "Couldn't open the selected photo.", "Не удалось открыть выбранное фото.")
                self.controllerInteraction?.displayUndo(.info(title: nil, text: text, timeout: nil, customUndoText: nil))
            }
        })
        self.astroRecentPhotoRequest = request
        request.present(authorization: permit.changes)
    }
}
