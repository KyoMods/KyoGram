import Foundation

public enum AstroChatEffect: String, CaseIterable {
    case bubbleGlow
    case hideDeleteParticles
    case sendLandingPulse
    case risingMessageText
}

public struct AstroChatEffectsPreferences {
    public static let shared = AstroChatEffectsPreferences()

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
        self.defaults.set(enabled, forKey: self.key(effect, accountId: accountId))
    }

    public func usesDeleteParticles(accountId: Int64, supported: Bool, reduceMotion: Bool) -> Bool {
        return supported && !reduceMotion && !self.isEnabled(.hideDeleteParticles, accountId: accountId)
    }

    public func usesMotionEffect(_ effect: AstroChatEffect, accountId: Int64, reduceMotion: Bool) -> Bool {
        guard effect == .sendLandingPulse || effect == .risingMessageText else { return false }
        return !reduceMotion && self.isEnabled(effect, accountId: accountId)
    }

    public func usesBubbleGlow(accountId: Int64, reduceTransparency: Bool, increaseContrast: Bool) -> Bool {
        return !reduceTransparency && !increaseContrast && self.isEnabled(.bubbleGlow, accountId: accountId)
    }
}
