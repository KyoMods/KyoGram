import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

#if canImport(UIKit)
import UIKit

/// Re-check an optional decoration immediately when the user changes its accessibility fallback.
public final class AstroProfileDecorationAccessibilityObserver {
    private let observers: [NSObjectProtocol]

    public init(update: @escaping () -> Void) {
        self.observers = [
            UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
            UIContentSizeCategory.didChangeNotification,
            AstroProfilePreferences.decorationDidChange
        ].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                update()
            }
        }
    }

    deinit {
        for observer in self.observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
#endif

public enum AstroProfileOption: String, CaseIterable {
    case peerId, photoDataCenter, creationDate, registrationDate, mutualContact
}

public enum AstroProfileDecoration: String, CaseIterable {
    case statusGlass
    case giftGlass
    case avatarRing
    case floatingBubbles
    case cardLayout
}

/// Keeps the early UIKit "will deactivate" and window-visibility events authoritative
/// while the corresponding UIKit properties are still catching up.
public struct AstroProfileBubbleHostActivity {
    private var windowVisible = false
    private var sceneActive = false

    public init() {}

    public mutating func reset(windowVisible: Bool, sceneActive: Bool) {
        self.windowVisible = windowVisible
        self.sceneActive = sceneActive
    }

    public mutating func setWindowVisible(_ value: Bool) {
        self.windowVisible = value
    }

    public mutating func setSceneActive(_ value: Bool) {
        self.sceneActive = value
    }

    public func allowsMotion(currentWindowVisible: Bool, currentSceneActive: Bool) -> Bool {
        return self.windowVisible && self.sceneActive && currentWindowVisible && currentSceneActive
    }
}

public struct AstroProfilePreferences {
    public static let metadataDidChange = Notification.Name("KyoGram.profileMetadata.changed")
    public static let decorationDidChange = Notification.Name("KyoGram.profileDecoration.changed")
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public subscript(option: AstroProfileOption) -> Bool {
        get {
            let key = "AstroGram.profile.\(option.rawValue)"
            if (option == .peerId || option == .photoDataCenter), self.defaults.object(forKey: key) == nil {
                return self.defaults.bool(forKey: "AstroGram.profile.identifiers")
            }
            return self.defaults.bool(forKey: key)
        }
        nonmutating set {
            let changed = self[option] != newValue
            self.defaults.set(newValue, forKey: "AstroGram.profile.\(option.rawValue)")
            if changed, self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.metadataDidChange, object: nil)
            }
        }
    }

    public enum Identifier: Equatable {
        case peerId(Int64)
        case photoDataCenter(Int)
    }

    /// The DC belongs to the available photo resource, not the person's account
    /// or location. Neither value should surface in a secret-chat-specific profile.
    public func identifiers(peerId: Int64, photoDataCenter: Int?, isSecretChat: Bool) -> [Identifier] {
        guard !isSecretChat else { return [] }
        var result: [Identifier] = []
        if self[.peerId] {
            result.append(.peerId(peerId))
        }
        if self[.photoDataCenter], let photoDataCenter, photoDataCenter > 0 {
            result.append(.photoDataCenter(photoDataCenter))
        }
        return result
    }

    public func decoration(_ option: AstroProfileDecoration, accountRecordId: Int64) -> Bool {
        return self.defaults.bool(forKey: "AstroGram.profileDecoration.\(accountRecordId).\(option.rawValue)")
    }

    public func setDecoration(_ option: AstroProfileDecoration, enabled: Bool, accountRecordId: Int64) {
        guard enabled != self.decoration(option, accountRecordId: accountRecordId) else { return }
        self.defaults.set(enabled, forKey: "AstroGram.profileDecoration.\(accountRecordId).\(option.rawValue)")
        if self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.decorationDidChange, object: nil)
        }
    }

    public enum BubbleMode { case hidden, still, animated }

    public func ownProfileBubbleMode(accountRecordId: Int64, ownVisibleProfile: Bool, primaryActiveAndUnlocked: Bool, allowsTransparency: Bool, prefersStill: Bool) -> BubbleMode {
        guard ownVisibleProfile, primaryActiveAndUnlocked, allowsTransparency,
              self.decoration(.floatingBubbles, accountRecordId: accountRecordId) else { return .hidden }
        return prefersStill ? .still : .animated
    }

    /// The accent is painted as a translucent 1 pt rim. Compare its *painted*
    /// luminance with the real surface, not the opaque source colour.
    public static let bubbleRimOpacity: CGFloat = 0.56
    public enum BubbleInk { case accent, black, white }
    public static func bubbleInk(accent: (CGFloat, CGFloat, CGFloat), surface: (CGFloat, CGFloat, CGFloat), coloredCover: Bool) -> BubbleInk {
        typealias RGB = (CGFloat, CGFloat, CGFloat)
        func luminance(_ color: RGB) -> CGFloat {
            func linear(_ v: CGFloat) -> CGFloat {
                let v = min(1, max(0, v))
                return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(color.0) + 0.7152 * linear(color.1) + 0.0722 * linear(color.2)
        }
        let base = luminance(surface) + 0.05
        func rimContrast(_ ink: RGB) -> CGFloat {
            let a = Self.bubbleRimOpacity
            let painted = luminance((a * ink.0 + (1 - a) * surface.0, a * ink.1 + (1 - a) * surface.1, a * ink.2 + (1 - a) * surface.2)) + 0.05
            return max(base, painted) / min(base, painted)
        }
        // Coloured/patterned covers keep their existing neutral rim.
        if coloredCover { return base / 0.05 >= 1.05 / base ? .black : .white }
        if rimContrast(accent) >= 1.5 { return .accent }
        return rimContrast((0, 0, 0)) > rimContrast((1, 1, 1)) ? .black : .white
    }

    #if canImport(UIKit)
    public static func bubbleTint(accent: UIColor, cover: UIColor?, plainSurface: UIColor) -> UIColor {
        func rgb(_ color: UIColor) -> (CGFloat, CGFloat, CGFloat)? {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
            if color.getRed(&r, green: &g, blue: &b, alpha: nil) { return (r, g, b) }
            if color.getWhite(&r, alpha: nil) { return (r, r, r) }
            return nil
        }
        guard let surface = rgb(cover ?? plainSurface), let accentRGB = rgb(accent) else { return accent }
        switch Self.bubbleInk(accent: accentRGB, surface: surface, coloredCover: cover != nil) {
        case .black: return .black
        case .white: return .white
        case .accent: return accent
        }
    }

    /// Paint the production bubble, leaving its motion and attachment with the profile host.
    public static func paintFloatingBubble(_ layer: CALayer, frame: CGRect, tint: UIColor) {
        layer.frame = frame
        layer.cornerRadius = frame.width * 0.5
        layer.borderWidth = 1.0
        layer.borderColor = tint.withAlphaComponent(Self.bubbleRimOpacity).cgColor
        layer.backgroundColor = tint.withAlphaComponent(0.14).cgColor
    }

    /// Called for existing layers too: entering Low Power Mode must stop drift
    /// immediately and leaving it must resume without stacking animations.
    public static func updateFloatingBubbleDrift(_ layer: CALayer, index: Int, animated: Bool) {
        let key = "KyoGram.profileBubbleDrift"
        if !animated {
            if layer.animation(forKey: key) != nil { layer.removeAnimation(forKey: key) }
        } else if layer.animation(forKey: key) == nil {
            let drift = CABasicAnimation(keyPath: "transform.translation.y")
            drift.fromValue = 0.0
            drift.toValue = index.isMultiple(of: 2) ? -6.0 : 6.0
            drift.duration = 4.8 + Double(index) * 0.73
            drift.autoreverses = true
            drift.repeatCount = .infinity
            drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(drift, forKey: key)
        }
    }
    #endif

    /// The portrait band contains the effect; the name and navigation controls are excluded.
    public static func floatingBubbleRegion(horizontalBand: CGRect, avatarFrame: CGRect, navigationBottom: CGFloat) -> CGRect? {
        let top = max(avatarFrame.minY, navigationBottom + 2.0)
        let bottom = avatarFrame.maxY
        guard [horizontalBand.minX, horizontalBand.width, top, bottom, navigationBottom].allSatisfy(\.isFinite),
              horizontalBand.width >= 150.0, bottom - top >= 34.0 else {
            return nil
        }
        return CGRect(x: horizontalBand.minX, y: top, width: horizontalBand.width, height: bottom - top)
    }

    /// Returns at most four bubbles, with room for their small, vertical compositor motion.
    public static func floatingBubbleLayout(size: CGSize) -> [CGRect] {
        guard size.width.isFinite, size.height.isFinite, size.width >= 150.0, size.height >= 34.0 else { return [] }
        let relativePositions: [(CGFloat, CGFloat, CGFloat)] = [
            (0.18, 0.60, 33.0), (0.28, 0.32, 19.0), (0.76, 0.43, 41.0), (0.87, 0.71, 23.0)
        ]
        return relativePositions.map { horizontal, vertical, preferredDiameter in
            let diameter = min(preferredDiameter, size.height - 14.0)
            let x = min(max(diameter / 2.0, size.width * horizontal), size.width - diameter / 2.0)
            let floor = diameter / 2.0 + 7.0
            let y = min(max(floor, size.height * vertical), size.height - floor)
            return CGRect(x: x - diameter / 2.0, y: y - diameter / 2.0, width: diameter, height: diameter)
        }
    }

    /// Never materialize a status that Telegram suppressed, or use stale peer data on a reused header.
    public static func decorationForDisplayedEmojiStatus(displayedFileId: Int64?, peerStatusFileId: Int64?, isCollectible: Bool) -> AstroProfileDecoration? {
        guard let displayedFileId, displayedFileId == peerStatusFileId else { return nil }
        return isCollectible ? .giftGlass : .statusGlass
    }

    public func usesDecoration(_ option: AstroProfileDecoration, accountRecordId: Int64, hasExistingContent: Bool, reduceTransparency: Bool, increaseContrast: Bool) -> Bool {
        return hasExistingContent && !reduceTransparency && !increaseContrast && self.decoration(option, accountRecordId: accountRecordId)
    }

    /// Recompute from the current account preference whenever the installed preview changes.
    /// Only actual rendered gift frames contribute to the backing; a placeholder never does.
    public func giftPreviewGlassFrames(accountRecordId: Int64, decodedIconFrames: [CGRect], reduceTransparency: Bool, increaseContrast: Bool) -> [CGRect] {
        guard self.usesDecoration(.giftGlass, accountRecordId: accountRecordId, hasExistingContent: !decodedIconFrames.isEmpty, reduceTransparency: reduceTransparency, increaseContrast: increaseContrast) else {
            return []
        }
        let visible = decodedIconFrames.filter { frame in
            !frame.isEmpty && !frame.isInfinite && [frame.minX, frame.minY, frame.maxX, frame.maxY].allSatisfy(\.isFinite)
        }.sorted { $0.minX < $1.minX }

        // At most three icons arrive independently. Keep neighbours in one pill, but
        // never bridge an undecoded slot just because icons on both sides are ready.
        var runs: [CGRect] = []
        for icon in visible {
            let frame = icon.insetBy(dx: -1.5, dy: -1.5)
            if let last = runs.indices.last, runs[last].intersects(frame) {
                runs[last] = runs[last].union(frame)
            } else {
                runs.append(frame)
            }
        }
        return runs
    }

    /// Bounds of the stroke centerline in the actual (independently scaled) photo, not the story indicator.
    public static func ownPhotoAccentRingFrame(size: CGSize) -> CGRect? {
        guard size.width.isFinite, size.height.isFinite, min(size.width, size.height) >= 32 else { return nil }
        return CGRect(origin: .zero, size: size).insetBy(dx: 2.5, dy: 2.5)
    }

    public func usesOwnPhotoAccentRing(accountRecordId: Int64, hasOwnPhoto: Bool, hasStoryIndicator: Bool, isExpanded: Bool, reduceTransparency: Bool, increaseContrast: Bool) -> Bool {
        guard !isExpanded else { return false }
        return self.usesDecoration(.avatarRing, accountRecordId: accountRecordId, hasExistingContent: hasOwnPhoto, reduceTransparency: reduceTransparency, increaseContrast: increaseContrast)
    }

    private static func normalizedAlias(_ raw: String?) -> String? {
        guard let raw else { return nil }
        // A pasted tab is a layout instruction in a native label, not a visible name
        // character. Fold runs of tabs/line breaks while keeping ordinary spaces and
        // complete graphemes (including emoji ZWJ sequences) untouched.
        var oneLine = ""
        var separating = false
        for character in raw {
            if character.isNewline || character == "\t" {
                if !separating { oneLine.append(" ") }
                separating = true
            } else if !character.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) {
                oneLine.append(character)
                separating = false
            }
        }
        let trimmed = oneLine.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = String(trimmed.prefix(48)).trimmingCharacters(in: .whitespacesAndNewlines)
        // A name made only of spaces, fillers or variation selectors is not a displayed name.
        // Keep these scalars in meaningful names: e.g. selectors and ZWJ in an emoji sequence.
        guard value.unicodeScalars.contains(where: {
            !CharacterSet.whitespacesAndNewlines.contains($0) && !$0.properties.isDefaultIgnorableCodePoint
        }) else { return nil }
        return value
    }

    public func alias(accountId: Int64) -> String? {
        return Self.normalizedAlias(self.defaults.string(forKey: "AstroGram.profile.localAlias.\(accountId)"))
    }

    /// Presentation only: never replace account or peer identity in the data model.
    public func ownHeaderAlias(accountId: Int64, viewedPeerId: Int64, isOwnProfileSurface: Bool) -> String? {
        guard isOwnProfileSurface, accountId == viewedPeerId else { return nil }
        return self.alias(accountId: accountId)
    }

    public func setAlias(_ raw: String, accountId: Int64) {
        let key = "AstroGram.profile.localAlias.\(accountId)"
        let stored = self.defaults.string(forKey: key)
        let value = Self.normalizedAlias(raw)
        guard stored != value else { return }
        if let value {
            self.defaults.set(value, forKey: key)
        } else {
            self.defaults.removeObject(forKey: key)
        }
        if Self.normalizedAlias(stored) != value, self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.decorationDidChange, object: nil)
        }
    }

    public enum FactSource {
        case person(isSelf: Bool, isBot: Bool, isDeleted: Bool, mutual: Bool)
        case group(created: Int32)
        case channel(date: Int32, hasLeft: Bool)
    }

    public enum Fact: Equatable {
        case mutual(Bool)
        case created(Int32)
    }

    public func fact(from source: FactSource, isSecretChat: Bool) -> Fact? {
        guard !isSecretChat else { return nil }
        switch source {
        case let .person(isSelf, isBot, isDeleted, mutual):
            guard self[.mutualContact], !isSelf, !isBot, !isDeleted else { return nil }
            return .mutual(mutual)
        case let .group(created):
            return self[.creationDate] && created > 0 ? .created(created) : nil
        case let .channel(date, hasLeft):
            // For a current member, Telegram may return when they joined instead.
            return self[.creationDate] && hasLeft && date > 0 ? .created(date) : nil
        }
    }

    public enum RegistrationDisplay: Equatable {
        case month(monthIndex: Int32, yearSince1900: Int32)
        case unavailable
    }

    /// The official cached month is the only source; never infer it from an ID or activity.
    public func registrationDisplay(serverValue: String?, isOwnProfile: Bool, isBot: Bool, isDeleted: Bool, isSecretChat: Bool) -> RegistrationDisplay? {
        guard self[.registrationDate], !isOwnProfile, !isBot, !isDeleted, !isSecretChat else { return nil }
        guard let month = Self.registrationMonth(serverValue) else { return .unavailable }
        return .month(monthIndex: month.monthIndex, yearSince1900: month.yearSince1900)
    }

    public static func registrationMonth(_ value: String?) -> (monthIndex: Int32, yearSince1900: Int32)? {
        guard let value else { return nil }
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, let month = Int32(parts[0]), let year = Int32(parts[1]),
              (1 ... 12).contains(month), (2013 ... 9999).contains(year) else { return nil }
        return (month - 1, year - 1900)
    }
}
