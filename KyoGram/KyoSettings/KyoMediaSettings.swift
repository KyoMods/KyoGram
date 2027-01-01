import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public enum KyoRoundCamera: String, CaseIterable {
    case front
    case back
    case lastUsed
    case ask

    public func initialFrontCamera(lastUsedFront: Bool) -> Bool? {
        switch self {
        case .front:
            return true
        case .back:
            return false
        case .lastUsed:
            return lastUsedFront
        case .ask:
            return nil
        }
    }
}

// A choice only authorizes the next recording gesture, never starts capture by itself.
public struct KyoRoundCameraSelection {
    private var nextFrontCamera: Bool?

    public init() {}

    public mutating func select(front: Bool) {
        self.nextFrontCamera = front
    }

    public mutating func clear() {
        self.nextFrontCamera = nil
    }

    public mutating func consume(configuredFront: Bool?) -> Bool? {
        let front = configuredFront ?? self.nextFrontCamera
        self.clear()
        return front
    }
}

public enum KyoStoryCamera: String, CaseIterable {
    case lastUsed
    case front
    case back

    public var frontOverride: Bool? {
        switch self {
        case .lastUsed:
            return nil
        case .front:
            return true
        case .back:
            return false
        }
    }
}

public enum KyoRoundZoom {
    public static let range: ClosedRange<Double> = 1.0 ... 4.0

    public static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return self.range.lowerBound }
        return max(self.range.lowerBound, min(self.range.upperBound, value))
    }
}

public enum KyoTranscriptFormatting {
    // Change display whitespace only. Pending recognizer output is still mutable.
    private static let phraseSeparator = try? NSRegularExpression(
        pattern: #"([!?…。！？]+["”»\)\]]*|(?<!\b[A-ZА-Я])(?<!\b[Mm][Rr])(?<!\b[Dd][Rr])\.["”»\)\]]*)[ \t]+(?=[\p{Lu}\p{Lo}])"#
    )

    private static let unspacedEastAsianSeparator = try? NSRegularExpression(
        pattern: #"([。！？]+[」』”’》）]*)(?=[\p{Han}\p{Hiragana}\p{Katakana}\p{Hangul}])"#
    )

    public static func displayText(_ text: String, enabled: Bool, isPending: Bool) -> String {
        guard enabled, !isPending, let separator = self.phraseSeparator else { return text }
        let spacedText = separator.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "$1\n")
        return self.unspacedEastAsianSeparator?.stringByReplacingMatches(in: spacedText, range: NSRange(spacedText.startIndex..., in: spacedText), withTemplate: "$1\n") ?? spacedText
    }
}

public enum KyoRoundBitrate: String, CaseIterable {
    case compact
    case standard
    case high

    public var bitsPerSecond: Int? {
        switch self {
        case .compact: return 750_000
        case .standard: return nil
        case .high: return 1_800_000
        }
    }
}

public enum KyoCapturedPhotoJPEG: String, CaseIterable {
    case compact
    case standard
    case maximum

    public var quality: Double {
        switch self {
        case .compact: return 0.78
        case .standard: return 0.93
        case .maximum: return 1.0
        }
    }
}

public enum KyoOfflineQueueSelection {
    // Voice playback runs from an explicitly tapped anchor to newer items.
    public static func newer<Index: Comparable>(_ entries: [Index], than anchor: Index, maximum: Int) -> [Index] {
        guard maximum > 0 else { return [] }
        return Array(orderedUniqueValues(entries).filter { $0 > anchor }.prefix(maximum))
    }

    public static func authorization(previous: Bool?, current: Bool) -> Bool {
        // A queue that ever lost its authorization must be rebuilt by another tap.
        return previous != false && current
    }

    private static func orderedUniqueValues<Index: Comparable>(_ values: [Index]) -> [Index] {
        var result: [Index] = []
        for value in values.sorted() where result.last != value {
            result.append(value)
        }
        return result
    }
}

public enum KyoRecentPhotoPolicy {
    public static let maximumFileBytes = 100_000_000
    public static let maximumPixelSide = 4096

    public static func accepts(byteCount: Int, imageCount: Int) -> Bool {
        return byteCount > 0 && byteCount <= self.maximumFileBytes && imageCount == 1
    }
}

public enum KyoChatVideoProfile: String, CaseIterable {
    case automatic
    case hd30
    case hd60
    case fullHD30
    case fullHD60

    public var format: (width: Int32, height: Int32, fps: Int32)? {
        switch self {
        case .automatic: return nil
        case .hd30: return (1280, 720, 30)
        case .hd60: return (1280, 720, 60)
        case .fullHD30: return (1920, 1080, 30)
        case .fullHD60: return (1920, 1080, 60)
        }
    }
}

public enum KyoOutgoingPhotoSize: String, CaseIterable {
    case standard
    case compact
    case detail

    public var maximumSide: Int32? {
        switch self {
        case .standard: return nil
        case .compact: return 960
        case .detail: return 2048
        }
    }
}

public enum KyoOutgoingPhotoQuality: String, CaseIterable {
    case standard
    case compact
    case detail

    public var jpegPercentage: Int32? {
        switch self {
        case .standard: return nil
        case .compact: return 48
        case .detail: return 84
        }
    }
}

public struct KyoPhotoSendEncoding {
    public let maximumSide: Int32?
    public let jpegPercentage: Int32?

    public static func fittedPixels(for source: CGSize, maximumSide: Int32) -> CGSize? {
        guard maximumSide > 0, source.width.isFinite, source.height.isFinite,
              source.width > 0.0, source.height > 0.0 else { return nil }
        let edge = CGFloat(maximumSide)
        let scale = min(1.0, edge / max(source.width, source.height))
        // Preserve the shorter axis of an extremely narrow pano after rounding.
        return CGSize(width: max(1.0, floor(source.width * scale)), height: max(1.0, floor(source.height * scale)))
    }

    public static func resolve(size: KyoOutgoingPhotoSize, quality: KyoOutgoingPhotoQuality, forceHD: Bool, isOrdinaryPhoto: Bool) -> Self? {
        guard isOrdinaryPhoto, !forceHD, size != .standard || quality != .standard else { return nil }
        return Self(maximumSide: size.maximumSide, jpegPercentage: quality.jpegPercentage)
    }
}

public enum KyoRoundImportGeometry {
    // At most sixty seconds, while keeping a non-empty selection at either edge.
    public static func trim(start: Double, end: Double, duration: Double, changingStart: Bool) -> Range<Double>? {
        guard start.isFinite, end.isFinite, duration.isFinite, duration >= 0.25 else { return nil }
        if changingStart {
            let start = min(max(0.0, start), duration - 0.25)
            return start ..< min(duration, min(start + 60.0, max(start + 0.25, end)))
        } else {
            let end = max(0.25, min(duration, end))
            return max(0.0, max(end - 60.0, min(end - 0.25, start))) ..< end
        }
    }

    public static func innerFrame(side: CGFloat, padding: CGFloat) -> CGRect {
        let inset = side * (padding.isFinite ? min(0.20, max(0.0, padding)) : 0.0)
        return CGRect(x: inset, y: inset, width: side - 2.0 * inset, height: side - 2.0 * inset)
    }

    public static func filledFrame(source: CGSize, side: CGFloat, x: CGFloat, y: CGFloat) -> CGRect? {
        guard source.width.isFinite, source.height.isFinite, side.isFinite, x.isFinite, y.isFinite,
              source.width > 0, source.height > 0, side > 0 else { return nil }
        let scale = side / min(source.width, source.height)
        let size = CGSize(width: source.width * scale, height: source.height * scale)
        guard size.width.isFinite, size.height.isFinite else { return nil }
        return CGRect(
            x: (side - size.width) * (min(1.0, max(-1.0, x)) + 1.0) * 0.5,
            y: (side - size.height) * (min(1.0, max(-1.0, y)) + 1.0) * 0.5,
            width: size.width, height: size.height
        )
    }
}

public enum KyoMusicQuickControlPolicy {
    public static func acceptsHold(at point: CGPoint, titleArea: CGRect, excludedAreas: [CGRect]) -> Bool {
        guard !titleArea.isNull, !titleArea.isEmpty, titleArea.contains(point) else { return false }
        return !excludedAreas.contains { $0.contains(point) }
    }
}

public enum KyoMusicPlayerLayout {
    public static func listTopInset(availableHeight: Double, fullScreen: Bool) -> Double {
        return fullScreen ? 0.0 : max(0.0, availableHeight - 217.0)
    }

    /// Opening a playlist and replacing it after a play-order change use the same geometry.
    public static func playlistLayout(size: CGSize, headerBottom: CGFloat, controlsHeight: CGFloat, fullScreen: Bool, canReorder: Bool) -> (frame: CGRect, topInset: CGFloat) {
        let height = max(0.0, size.height - headerBottom - controlsHeight)
        let frame = CGRect(x: 0.0, y: headerBottom, width: size.width, height: height)
        let topInset = canReorder ? 0.0 : CGFloat(listTopInset(availableHeight: Double(height), fullScreen: fullScreen))
        return (frame, topInset)
    }
}

public enum KyoVideoControlsPlacement {
    public static func verticalOffset(container: Double, controls: Double, top: Double, reservedBottom: Double, preferBottom: Bool) -> Double {
        let centered = max(0.0, floor((container - controls) / 2.0))
        guard preferBottom else { return centered }
        let bottom = floor(container - controls - reservedBottom)
        return bottom >= top ? bottom : centered
    }
}

public enum KyoGalleryMerge {
    // When either tag has more history, don't display another tag's distant entries
    // beyond its loaded boundary. The pager will fetch the next shared window.
    public static func orderedWindow<Entry, Index: Comparable, ID: Hashable>(
        _ first: [Entry],
        _ second: [Entry],
        indexedBy index: (Entry) -> Index,
        identifiedBy id: (Entry) -> ID,
        hasEarlier: (Bool, Bool),
        hasLater: (Bool, Bool),
        including: (Entry) -> Bool = { _ in true }
    ) -> [Entry] {
        let lower = [hasEarlier.0 ? first.first.map(index) : nil, hasEarlier.1 ? second.first.map(index) : nil].compactMap { $0 }.max()
        let upper = [hasLater.0 ? first.last.map(index) : nil, hasLater.1 ? second.last.map(index) : nil].compactMap { $0 }.min()
        var seen = Set<ID>()
        return (first + second).sorted { index($0) < index($1) }.filter { entry in
            let value = index(entry)
            if let lower, value < lower { return false }
            if let upper, value > upper { return false }
            return including(entry) && seen.insert(id(entry)).inserted
        }
    }
}

public struct KyoMediaSettings {
    private static let roundCameraKey = "KyoGram.roundCamera"
    private static let roundLastFrontKey = "KyoGram.roundLastFrontCamera"
    private static let storyCameraKey = "KyoGram.storyCamera"
    private static let preserveRoundZoomKey = "KyoGram.preserveRoundZoom"
    private static let ultraWideRoundCameraKey = "KyoGram.ultraWideRoundCamera"
    private static let roundBitrateKey = "KyoGram.roundBitrate"
    private static let roundBuiltInMicKey = "KyoGram.roundBuiltInMicrophone"
    private static let offlineVoiceQueueKey = "KyoGram.offlineVoiceQueue"
    private static let voiceBuiltInMicKey = "KyoGram.voiceBuiltInMicrophone"
    private static let galleryCameraKey = "KyoGram.galleryCamera"
    private static let galleryLiveCameraKey = "KyoGram.galleryLiveCameraPreview"
    private static let outgoingPhotoSizeKey = "KyoGram.outgoingPhotoSize"
    private static let outgoingPhotoQualityKey = "KyoGram.outgoingPhotoQuality"
    private static let frontChatVideoProfileKey = "KyoGram.frontChatVideoProfile"
    private static let rearChatVideoProfileKey = "KyoGram.rearChatVideoProfile"
    private static let capturedPhotoJPEGKey = "KyoGram.capturedPhotoJPEG"
    private static let capturedPhotoHDKey = "KyoGram.capturedPhotoHD"
    private static let galleryPhotoHDKey = "KyoGram.galleryPhotoHD"
    private static let combineGalleryMediaKey = "KyoGram.combineGalleryMedia"
    private static let fullScreenMusicKey = "KyoGram.fullScreenMusicPlayer"
    private static let appleMusicPlayerUIKey = "KyoGram.appleMusicPlayerUI"
    private static let appleMusicLyricsEnabledKey = "KyoGram.appleMusicLyricsEnabled"
    private static let appleMusicLyricsWordEmulationKey = "KyoGram.appleMusicLyricsWordEmulation"
    private static let appleMusicAutoArtworkKey = "KyoGram.appleMusicAutoArtwork"
    private static let keepAudioPlayingInBackgroundKey = "KyoGram.keepAudioPlayingInBackground"
    public static let musicPreferencesDidChange = Notification.Name("KyoGram.mediaMusicPreferencesDidChange")
    private static let bottomVideoControlsKey = "KyoGram.bottomVideoControls"
    private static let higherVideoQualityKey = "KyoGram.higherVideoQuality"
    private static let showQuickTranslationKey = "KyoGram.showQuickTranslation"
    private static let splitTranscriptionKey = "KyoGram.splitTranscription"
    private static let confirmCallKey = "KyoGram.confirmOutgoingCall"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var roundCamera: KyoRoundCamera {
        get { self.defaults.string(forKey: Self.roundCameraKey).flatMap(KyoRoundCamera.init(rawValue:)) ?? .front }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.roundCameraKey) }
    }

    public var roundLastUsedFront: Bool {
        get { self.defaults.object(forKey: Self.roundLastFrontKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.roundLastFrontKey) }
    }

    public var storyCamera: KyoStoryCamera {
        get { self.defaults.string(forKey: Self.storyCameraKey).flatMap(KyoStoryCamera.init(rawValue:)) ?? .lastUsed }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.storyCameraKey) }
    }

    public var preserveRoundZoom: Bool {
        get { self.defaults.bool(forKey: Self.preserveRoundZoomKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.preserveRoundZoomKey) }
    }

    public var roundBitrate: KyoRoundBitrate {
        get { self.defaults.string(forKey: Self.roundBitrateKey).flatMap(KyoRoundBitrate.init(rawValue:)) ?? .standard }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.roundBitrateKey) }
    }

    public var ultraWideRoundCamera: Bool {
        get { self.defaults.bool(forKey: Self.ultraWideRoundCameraKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.ultraWideRoundCameraKey) }
    }

    public var roundBuiltInMicrophone: Bool {
        get { self.defaults.bool(forKey: Self.roundBuiltInMicKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.roundBuiltInMicKey) }
    }

    public var offlineVoiceQueue: Bool {
        get { self.defaults.bool(forKey: Self.offlineVoiceQueueKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.offlineVoiceQueueKey) }
    }

    public var voiceBuiltInMicrophone: Bool {
        get { self.defaults.bool(forKey: Self.voiceBuiltInMicKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.voiceBuiltInMicKey) }
    }

    public var galleryCamera: Bool {
        get { self.defaults.object(forKey: Self.galleryCameraKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.galleryCameraKey) }
    }

    public var galleryLiveCameraPreview: Bool {
        get { self.defaults.object(forKey: Self.galleryLiveCameraKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.galleryLiveCameraKey) }
    }

    public var outgoingPhotoSize: KyoOutgoingPhotoSize {
        get { self.defaults.string(forKey: Self.outgoingPhotoSizeKey).flatMap(KyoOutgoingPhotoSize.init(rawValue:)) ?? .standard }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.outgoingPhotoSizeKey) }
    }

    public var outgoingPhotoQuality: KyoOutgoingPhotoQuality {
        get { self.defaults.string(forKey: Self.outgoingPhotoQualityKey).flatMap(KyoOutgoingPhotoQuality.init(rawValue:)) ?? .standard }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.outgoingPhotoQualityKey) }
    }

    public var frontChatVideoProfile: KyoChatVideoProfile {
        get { self.defaults.string(forKey: Self.frontChatVideoProfileKey).flatMap(KyoChatVideoProfile.init(rawValue:)) ?? .automatic }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.frontChatVideoProfileKey) }
    }

    public var rearChatVideoProfile: KyoChatVideoProfile {
        get { self.defaults.string(forKey: Self.rearChatVideoProfileKey).flatMap(KyoChatVideoProfile.init(rawValue:)) ?? .automatic }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.rearChatVideoProfileKey) }
    }

    public var capturedPhotoJPEG: KyoCapturedPhotoJPEG {
        get { self.defaults.string(forKey: Self.capturedPhotoJPEGKey).flatMap(KyoCapturedPhotoJPEG.init(rawValue:)) ?? .standard }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.capturedPhotoJPEGKey) }
    }

    public var capturedPhotoHD: Bool {
        get { self.defaults.bool(forKey: Self.capturedPhotoHDKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.capturedPhotoHDKey) }
    }

    public var galleryPhotoHD: Bool {
        get { self.defaults.bool(forKey: Self.galleryPhotoHDKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.galleryPhotoHDKey) }
    }

    public var combineGalleryMedia: Bool {
        get { self.defaults.bool(forKey: Self.combineGalleryMediaKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.combineGalleryMediaKey) }
    }

    public var fullScreenMusicPlayer: Bool {
        get { self.defaults.bool(forKey: Self.fullScreenMusicKey) }
        nonmutating set {
            self.defaults.set(newValue, forKey: Self.fullScreenMusicKey)
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.musicPreferencesDidChange, object: nil)
            }
        }
    }

    public var appleMusicPlayerUI: Bool {
        get { self.defaults.bool(forKey: Self.appleMusicPlayerUIKey) }
        nonmutating set {
            self.defaults.set(newValue, forKey: Self.appleMusicPlayerUIKey)
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.musicPreferencesDidChange, object: nil)
            }
        }
    }

    public var appleMusicLyricsEnabled: Bool {
        get { self.defaults.object(forKey: Self.appleMusicLyricsEnabledKey) as? Bool ?? true }
        nonmutating set {
            self.defaults.set(newValue, forKey: Self.appleMusicLyricsEnabledKey)
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.musicPreferencesDidChange, object: nil)
            }
        }
    }

    public var appleMusicLyricsWordEmulation: Bool {
        get { self.defaults.object(forKey: Self.appleMusicLyricsWordEmulationKey) as? Bool ?? true }
        nonmutating set {
            self.defaults.set(newValue, forKey: Self.appleMusicLyricsWordEmulationKey)
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.musicPreferencesDidChange, object: nil)
            }
        }
    }

    public var appleMusicAutoArtwork: Bool {
        get { self.defaults.object(forKey: Self.appleMusicAutoArtworkKey) as? Bool ?? true }
        nonmutating set {
            self.defaults.set(newValue, forKey: Self.appleMusicAutoArtworkKey)
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.musicPreferencesDidChange, object: nil)
            }
        }
    }

    public var keepAudioPlayingInBackground: Bool {
        get { self.defaults.object(forKey: Self.keepAudioPlayingInBackgroundKey) as? Bool ?? true }
        nonmutating set {
            self.defaults.set(newValue, forKey: Self.keepAudioPlayingInBackgroundKey)
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.musicPreferencesDidChange, object: nil)
            }
        }
    }

    public var bottomVideoControls: Bool {
        get { self.defaults.bool(forKey: Self.bottomVideoControlsKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.bottomVideoControlsKey) }
    }

    public var higherVideoQuality: Bool {
        get { self.defaults.bool(forKey: Self.higherVideoQualityKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.higherVideoQualityKey) }
    }

    public var showQuickTranslation: Bool {
        get { self.defaults.bool(forKey: Self.showQuickTranslationKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.showQuickTranslationKey) }
    }

    public var splitTranscription: Bool {
        get { self.defaults.bool(forKey: Self.splitTranscriptionKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.splitTranscriptionKey) }
    }

    public var confirmOutgoingCall: Bool {
        get { self.defaults.bool(forKey: Self.confirmCallKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.confirmCallKey) }
    }
}
