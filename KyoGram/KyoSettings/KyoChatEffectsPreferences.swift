import Foundation

public enum KyoChatEffect: String, CaseIterable {
    case bubbleGlow
    case hideDeleteParticles
    case sendLandingPulse
    case risingMessageText
    case typingWave
    case authorMiniAvatar
    case wallpaperGlow
    case winterWallpaper
    case messageGlassTint
}

public enum KyoBubbleGlowStyle: Equatable {
    case off, softHalo, solidOutline
}

public enum KyoInlineButtonGlass: String, CaseIterable {
    case stock
    case system
    case tinted
}

/// Keeps the two-axis composer flight in step and the opt-in landing barely perceptible.
public enum KyoTextSendMotion {
    public static let springDuration: Double = 0.38
    public static let horizontalDurationFraction: Double = 0.84
    public static let verticalStiffness: CGFloat = 300
    // Critical damping for mass 1. The native list follows this same spring.
    public static let verticalDamping: CGFloat = 2 * sqrt(verticalStiffness)
    public static let minimumBubbleScale: CGFloat = 0.97

    public static func landingOffset(bubbleHeight: CGFloat) -> Double? {
        guard bubbleHeight.isFinite, bubbleHeight >= 16 else { return nil }
        return -Double(min(1.25, bubbleHeight * 0.025))
    }
}

public struct KyoChatEffectsPreferences {
    public static let shared = KyoChatEffectsPreferences()
    public static let didChange = Notification.Name("KyoGram.chatEffects.changed")

    /// Only changes that alter an already displayed message row participate in its
    /// history diff. Wallpaper and one-shot arrival effects are independent.
    public struct RowAppearance: Equatable {
        fileprivate let bubbleGlow: KyoBubbleGlowStyle
        fileprivate let bubbleTint: Bool
        fileprivate let miniAvatar: Bool
        fileprivate let inlineGlass: KyoInlineButtonGlass
    }

    public static func rowAppearanceDidChange(accountId: Int64) -> Notification.Name {
        Notification.Name("KyoGram.chatEffects.rowAppearance.\(accountId)")
    }

    public func rowAppearance(accountId: Int64, reduceTransparency: Bool, increaseContrast: Bool) -> RowAppearance {
        let allowsGlass = !reduceTransparency && !increaseContrast
        return RowAppearance(
            bubbleGlow: self.bubbleGlowStyle(accountId: accountId, reduceTransparency: reduceTransparency, increaseContrast: increaseContrast),
            bubbleTint: allowsGlass && self.isEnabled(.messageGlassTint, accountId: accountId),
            miniAvatar: self.isEnabled(.authorMiniAvatar, accountId: accountId),
            inlineGlass: allowsGlass ? self.inlineButtonGlass(accountId: accountId) : .stock
        )
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ effect: KyoChatEffect, accountId: Int64) -> String {
        return "KyoGram.chatEffects.\(accountId).\(effect.rawValue)"
    }

    public func isEnabled(_ effect: KyoChatEffect, accountId: Int64) -> Bool {
        return self.defaults.bool(forKey: self.key(effect, accountId: accountId))
    }

    public func setEnabled(_ effect: KyoChatEffect, enabled: Bool, accountId: Int64) {
        guard enabled != self.isEnabled(effect, accountId: accountId) else { return }
        self.defaults.set(enabled, forKey: self.key(effect, accountId: accountId))
        if self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.didChange, object: nil)
            switch effect {
            case .bubbleGlow, .messageGlassTint, .authorMiniAvatar:
                NotificationCenter.default.post(name: Self.rowAppearanceDidChange(accountId: accountId), object: nil)
            default:
                break
            }
        }
    }

    public func playsWallpaperGlow(accountId: Int64, compatibleWallpaper: Bool, visibleAndActive: Bool, accessibilityPrefersStill: Bool, powerPrefersStill: Bool) -> Bool {
        return self.playsWallpaperDecoration(.wallpaperGlow, accountId: accountId, compatibleWallpaper: compatibleWallpaper, visibleAndActive: visibleAndActive, accessibilityPrefersStill: accessibilityPrefersStill, powerPrefersStill: powerPrefersStill)
    }

    public func playsWallpaperDecoration(_ effect: KyoChatEffect, accountId: Int64, compatibleWallpaper: Bool, visibleAndActive: Bool, accessibilityPrefersStill: Bool, powerPrefersStill: Bool) -> Bool {
        guard effect == .wallpaperGlow || effect == .winterWallpaper else { return false }
        return compatibleWallpaper && visibleAndActive && !accessibilityPrefersStill && !powerPrefersStill && self.isEnabled(effect, accountId: accountId)
    }

    public static func winterParticleBirthRate(width: CGFloat) -> Float {
        guard width.isFinite && width > 0 else { return 0 }
        return Float(min(3.0, max(0.65, width / 180.0)))
    }

    public static func winterLightCount(width: CGFloat) -> Int {
        guard width.isFinite && width >= 64.0 else { return 0 }
        return Int(min(14.0, max(3.0, width / 48.0)))
    }

    public func usesDeleteParticles(accountId: Int64, supported: Bool, reduceMotion: Bool) -> Bool {
        return supported && !reduceMotion && !self.isEnabled(.hideDeleteParticles, accountId: accountId)
    }

    public func inlineButtonGlass(accountId: Int64) -> KyoInlineButtonGlass {
        let raw = self.defaults.string(forKey: "KyoGram.chatEffects.\(accountId).inlineButtonGlass")
        return raw.flatMap(KyoInlineButtonGlass.init(rawValue:)) ?? .stock
    }

    public func setInlineButtonGlass(_ style: KyoInlineButtonGlass, accountId: Int64) {
        guard self.inlineButtonGlass(accountId: accountId) != style else { return }
        self.defaults.set(style.rawValue, forKey: "KyoGram.chatEffects.\(accountId).inlineButtonGlass")
        if self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.didChange, object: nil)
            NotificationCenter.default.post(name: Self.rowAppearanceDidChange(accountId: accountId), object: nil)
        }
    }

    public func resolvedInlineButtonGlass(accountId: Int64, allowsRestyling: Bool, reduceTransparency: Bool, increaseContrast: Bool) -> KyoInlineButtonGlass {
        guard allowsRestyling, !reduceTransparency, !increaseContrast else { return .stock }
        return self.inlineButtonGlass(accountId: accountId)
    }

    public func showsAuthorMiniAvatar(accountId: Int64, hasVisibleDirectGroupAuthor: Bool, availableWidth: CGFloat, hasNativeAvatar: Bool = false, hasNativeAvatarHeader: Bool = false) -> Bool {
        return hasVisibleDirectGroupAuthor && !hasNativeAvatar && !hasNativeAvatarHeader && availableWidth >= 128.0 && self.isEnabled(.authorMiniAvatar, accountId: accountId)
    }

    public static func miniAvatarNameWidth(availableAfterStockBadges: CGFloat, extraBadgeWidth: CGFloat) -> CGFloat? {
        // The size of the extra image, its leading gap, and the header's standard padding.
        let width = availableAfterStockBadges - extraBadgeWidth - 25.0 - 8.0
        return width >= 44.0 ? width : nil
    }

    public func usesMotionEffect(_ effect: KyoChatEffect, accountId: Int64, reduceMotion: Bool) -> Bool {
        guard effect == .sendLandingPulse || effect == .risingMessageText || effect == .typingWave else { return false }
        return !reduceMotion && self.isEnabled(effect, accountId: accountId)
    }

    public func usesMessageGlassTint(accountId: Int64, reduceTransparency: Bool, increaseContrast: Bool) -> Bool {
        return !reduceTransparency && !increaseContrast && self.isEnabled(.messageGlassTint, accountId: accountId)
    }

    public func bubbleGlowStyle(accountId: Int64, reduceTransparency: Bool, increaseContrast: Bool) -> KyoBubbleGlowStyle {
        guard self.isEnabled(.bubbleGlow, accountId: accountId) else { return .off }
        return reduceTransparency || increaseContrast ? .solidOutline : .softHalo
    }

    /// Legacy query for translucent glow; the opaque accessible outline is a separate mode.
    public func usesBubbleGlow(accountId: Int64, reduceTransparency: Bool, increaseContrast: Bool) -> Bool {
        self.bubbleGlowStyle(accountId: accountId, reduceTransparency: reduceTransparency, increaseContrast: increaseContrast) == .softHalo
    }
}
