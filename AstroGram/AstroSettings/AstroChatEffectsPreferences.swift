import Foundation

public enum AstroChatEffect: String, CaseIterable {
    case bubbleGlow
    case hideDeleteParticles
    case sendLandingPulse
    case risingMessageText
    case typingWave
    case authorMiniAvatar
    case wallpaperGlow
}

public enum AstroInlineButtonGlass: String, CaseIterable {
    case stock
    case system
    case tinted
}

public struct AstroChatEffectsPreferences {
    public static let shared = AstroChatEffectsPreferences()
    public static let didChange = Notification.Name("AstroGram.chatEffects.changed")

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ effect: AstroChatEffect, accountId: Int64) -> String {
        return "AstroGram.chatEffects.\(accountId).\(effect.rawValue)"
    }

    public func isEnabled(_ effect: AstroChatEffect, accountId: Int64) -> Bool {
        return self.defaults.bool(forKey: self.key(effect, accountId: accountId))
    }

    public func setEnabled(_ effect: AstroChatEffect, enabled: Bool, accountId: Int64) {
        guard enabled != self.isEnabled(effect, accountId: accountId) else { return }
        self.defaults.set(enabled, forKey: self.key(effect, accountId: accountId))
        if self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.didChange, object: nil)
        }
    }

    public func playsWallpaperGlow(accountId: Int64, compatibleWallpaper: Bool, visibleAndActive: Bool, accessibilityPrefersStill: Bool, powerPrefersStill: Bool) -> Bool {
        return compatibleWallpaper && visibleAndActive && !accessibilityPrefersStill && !powerPrefersStill && self.isEnabled(.wallpaperGlow, accountId: accountId)
    }

    public func usesDeleteParticles(accountId: Int64, supported: Bool, reduceMotion: Bool) -> Bool {
        return supported && !reduceMotion && !self.isEnabled(.hideDeleteParticles, accountId: accountId)
    }

    public func inlineButtonGlass(accountId: Int64) -> AstroInlineButtonGlass {
        let raw = self.defaults.string(forKey: "AstroGram.chatEffects.\(accountId).inlineButtonGlass")
        return raw.flatMap(AstroInlineButtonGlass.init(rawValue:)) ?? .stock
    }

    public func setInlineButtonGlass(_ style: AstroInlineButtonGlass, accountId: Int64) {
        self.defaults.set(style.rawValue, forKey: "AstroGram.chatEffects.\(accountId).inlineButtonGlass")
    }

    public func resolvedInlineButtonGlass(accountId: Int64, allowsRestyling: Bool, reduceTransparency: Bool, increaseContrast: Bool) -> AstroInlineButtonGlass {
        guard allowsRestyling, !reduceTransparency, !increaseContrast else { return .stock }
        return self.inlineButtonGlass(accountId: accountId)
    }

    public func showsAuthorMiniAvatar(accountId: Int64, hasVisibleDirectGroupAuthor: Bool, availableWidth: CGFloat) -> Bool {
        return hasVisibleDirectGroupAuthor && availableWidth >= 128.0 && self.isEnabled(.authorMiniAvatar, accountId: accountId)
    }

    public static func miniAvatarNameWidth(availableAfterStockBadges: CGFloat, extraBadgeWidth: CGFloat) -> CGFloat? {
        // The size of the extra image, its leading gap, and the header's standard padding.
        let width = availableAfterStockBadges - extraBadgeWidth - 25.0 - 8.0
        return width >= 44.0 ? width : nil
    }

    public func usesMotionEffect(_ effect: AstroChatEffect, accountId: Int64, reduceMotion: Bool) -> Bool {
        guard effect == .sendLandingPulse || effect == .risingMessageText || effect == .typingWave else { return false }
        return !reduceMotion && self.isEnabled(effect, accountId: accountId)
    }

    public func usesBubbleGlow(accountId: Int64, reduceTransparency: Bool, increaseContrast: Bool) -> Bool {
        return !reduceTransparency && !increaseContrast && self.isEnabled(.bubbleGlow, accountId: accountId)
    }
}
