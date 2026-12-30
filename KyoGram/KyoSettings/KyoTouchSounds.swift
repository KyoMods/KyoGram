import Foundation

public enum KyoTouchSoundChoice: Int, CaseIterable {
    case off
    case softClick
    case lowTap
    case crispPop
    case warmWood
    case glassTick
    case silkDrop
    case softChime

    public var title: String {
        switch self {
        case .off: return "Off"
        case .softClick: return "Soft Click"
        case .lowTap: return "Low Tap"
        case .crispPop: return "Crisp Pop"
        case .warmWood: return "Warm Wood"
        case .glassTick: return "Glass Tick"
        case .silkDrop: return "Silk Drop"
        case .softChime: return "Soft Chime"
        }
    }

    public var frameCount: Int {
        switch self {
        case .off: return 0
        case .softClick: return 720
        case .lowTap: return 1_080
        case .crispPop: return 912
        case .warmWood: return 1_152
        case .glassTick: return 960
        case .silkDrop: return 1_488
        case .softChime: return 2_640
        }
    }

    /// Original short mono tones. No input audio, microphone, bundled sound, or network is needed.
    public func waveData() -> Data? {
        guard self != .off else { return nil }
        let sampleRate = 24_000
        let frameCount = self.frameCount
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
        var phase = 0.0
        var overtonePhase = 0.0
        let dt = 1.0 / Double(sampleRate)
        for frame in 0..<frameCount {
            let time = Double(frame) * dt
            let progress = Double(frame) / Double(frameCount - 1)
            let sample: Double
            switch self {
            case .off:
                sample = 0.0
            case .softClick:
                let attack = min(1.0, progress * 18.0)
                let envelope = attack * (1.0 - progress) * (1.0 - progress)
                let tone = 0.75 * sin(2 * .pi * 960 * time) + 0.25 * sin(2 * .pi * 1_430 * time)
                sample = tone * envelope * 6_000
            case .lowTap:
                let attack = min(1.0, progress * 18.0)
                let envelope = attack * (1.0 - progress) * (1.0 - progress)
                let tone = 0.82 * sin(2 * .pi * 380 * time) + 0.18 * sin(2 * .pi * 620 * time)
                sample = tone * envelope * 6_000
            case .crispPop:
                // Organic upward bubble pop.
                let freq = 320.0 + 440.0 * pow(progress, 0.72)
                phase += 2.0 * .pi * freq * dt
                let attack = sin(min(1.0, progress * 14.0) * .pi * 0.5)
                let decay = pow(1.0 - progress, 1.85) * exp(-progress * 1.4)
                let tone = 0.86 * sin(phase) + 0.14 * sin(phase * 2.0)
                sample = tone * attack * decay * 5_800
            case .warmWood:
                // Warm marimba / woodblock knock with fast-decaying upper partial.
                let attack = sin(min(1.0, progress * 22.0) * .pi * 0.5)
                let bodyEnv = pow(1.0 - progress, 2.0) * exp(-progress * 1.2)
                let knockEnv = pow(1.0 - progress, 4.5)
                let body = sin(2.0 * .pi * 540.0 * time)
                let harmonic = sin(2.0 * .pi * 1_080.0 * time) * knockEnv
                let click = sin(2.0 * .pi * 1_610.0 * time) * pow(1.0 - progress, 7.0)
                sample = (0.72 * body * bodyEnv + 0.22 * harmonic + 0.08 * click) * attack * 5_900
            case .glassTick:
                // Airy crystalline tick with shimmering octave tail.
                let attack = sin(min(1.0, progress * 30.0) * .pi * 0.5)
                let mainEnv = pow(1.0 - progress, 2.2) * exp(-progress * 1.6)
                let shimmerEnv = pow(1.0 - progress, 3.8)
                let tone = 0.72 * sin(2.0 * .pi * 1_480.0 * time) * mainEnv + 0.28 * sin(2.0 * .pi * 2_960.0 * time) * shimmerEnv
                sample = tone * attack * 5_200
            case .silkDrop:
                // Smooth downward water droplet glide.
                let freq = 1_020.0 - 500.0 * pow(progress, 0.8)
                phase += 2.0 * .pi * freq * dt
                overtonePhase += 2.0 * .pi * (freq * 1.5) * dt
                let attack = sin(min(1.0, progress * 16.0) * .pi * 0.5)
                let decay = pow(1.0 - progress, 1.65) * exp(-progress * 1.2)
                let shimmer = pow(1.0 - progress, 4.0)
                let tone = 0.84 * sin(phase) + 0.16 * sin(overtonePhase) * shimmer
                sample = tone * attack * decay * 5_600
            case .softChime:
                // Warm harmonic fifth bell (A5 + E6) with gentle bloom and clean fade.
                let attack = sin(min(1.0, progress * 18.0) * .pi * 0.5)
                let rootEnv = pow(1.0 - progress, 1.6) * exp(-progress * 1.8)
                let fifthEnv = pow(1.0 - progress, 2.1) * exp(-progress * 2.2)
                let sparkleEnv = pow(1.0 - progress, 3.6) * exp(-progress * 2.8)
                let tone = 0.58 * sin(2.0 * .pi * 880.0 * time) * rootEnv
                    + 0.30 * sin(2.0 * .pi * 1_318.5 * time) * fifthEnv
                    + 0.12 * sin(2.0 * .pi * 1_760.0 * time) * sparkleEnv
                sample = tone * attack * 5_600
            }
            let clamped = max(-6_000.0, min(6_000.0, sample))
            append(Int16(clamped.rounded()))
        }
        return data
    }
}

public enum KyoTouchSoundBlock: Equatable {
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
public struct KyoTouchSoundGate {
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

public struct KyoTouchSoundPreferences {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ accountId: Int64) -> String {
        return "KyoGram.touchSoundChoice.\(accountId)"
    }

    public func choice(accountId: Int64) -> KyoTouchSoundChoice {
        return KyoTouchSoundChoice(rawValue: self.defaults.integer(forKey: self.key(accountId))) ?? .off
    }

    public func set(_ choice: KyoTouchSoundChoice, accountId: Int64) {
        let key = self.key(accountId)
        if choice == .off {
            self.defaults.removeObject(forKey: key)
        } else {
            self.defaults.set(choice.rawValue, forKey: key)
        }
    }
}
