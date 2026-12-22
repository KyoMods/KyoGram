import Foundation

public enum AstroTouchSoundChoice: Int, CaseIterable {
    case off
    case softClick
    case lowTap

    public var title: String {
        switch self {
        case .off: return "Off"
        case .softClick: return "Soft Click"
        case .lowTap: return "Low Tap"
        }
    }

    /// Original short mono tones. No input audio, microphone, bundled sound, or network is needed.
    public func waveData() -> Data? {
        guard self != .off else { return nil }
        let sampleRate = 24_000
        let frameCount = self == .softClick ? 720 : 1_080
        let byteCount = UInt32(frameCount * 2)
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        append(UInt32(36) + byteCount)
        data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1)) // Linear PCM
        append(UInt16(1)) // Mono
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))
        append(UInt16(16))
        data.append(contentsOf: "data".utf8)
        append(byteCount)
        for frame in 0..<frameCount {
            let time = Double(frame) / Double(sampleRate)
            let progress = Double(frame) / Double(frameCount - 1)
            let attack = min(1.0, progress * 18.0)
            let envelope = attack * (1.0 - progress) * (1.0 - progress)
            let tone: Double
            if self == .softClick {
                tone = 0.75 * sin(2 * .pi * 960 * time) + 0.25 * sin(2 * .pi * 1_430 * time)
            } else {
                tone = 0.82 * sin(2 * .pi * 380 * time) + 0.18 * sin(2 * .pi * 620 * time)
            }
            append(Int16((tone * envelope * 6_000).rounded()))
        }
        return data
    }
}

public enum AstroTouchSoundBlock: Equatable {
    case disabled
    case accountUnavailable
    case audioBusy
    case nonSpeakerRoute
    case soundUnavailable
    case stale

    /// A preview explains the existing route guard; it does not change it.
    public static func outputRestriction(audioIsBusy: Bool, usesBuiltInSpeakerOnly: Bool) -> Self? {
        if audioIsBusy { return .audioBusy }
        if !usesBuiltInSpeakerOnly { return .nonSpeakerRoute }
        return nil
    }
}

/// Only dispatch UI feedback for a recent physical action. Application/account
/// and audio-session guards can complete asynchronously, after the next tap.
public struct AstroTouchSoundGate {
    private var lastPlayed: TimeInterval?
    private var newestRequest: TimeInterval?

    public init() {}

    public mutating func admit(requestedAt: TimeInterval, now: TimeInterval) -> Bool {
        guard requestedAt <= now, now - requestedAt <= 0.35 else { return false }
        // Account and audio readiness callbacks may arrive out of tap order.
        // A superseded tap must not play even if the latest tap was rate-limited.
        if let newestRequest, requestedAt <= newestRequest { return false }
        self.newestRequest = requestedAt
        if let lastPlayed, now - lastPlayed < 0.18 { return false }
        self.lastPlayed = now
        return true
    }
}

public struct AstroTouchSoundPreferences {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ accountId: Int64) -> String {
        return "AstroGram.touchSoundChoice.\(accountId)"
    }

    public func choice(accountId: Int64) -> AstroTouchSoundChoice {
        return AstroTouchSoundChoice(rawValue: self.defaults.integer(forKey: self.key(accountId))) ?? .off
    }

    public func set(_ choice: AstroTouchSoundChoice, accountId: Int64) {
        let key = self.key(accountId)
        if choice == .off {
            self.defaults.removeObject(forKey: key)
        } else {
            self.defaults.set(choice.rawValue, forKey: key)
        }
    }
}
