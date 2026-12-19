import Foundation

public enum AstroPowerOption: String, CaseIterable {
    case cap60, thermalAdaptation, pauseBackgroundPreviewLoading, protectAtCriticalHeat
}

public enum AstroThermalLevel {
    case nominal, fair, serious, critical

    #if os(iOS)
    public static var current: AstroThermalLevel {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return .nominal
        case .fair: return .fair
        case .serious: return .serious
        case .critical: return .critical
        @unknown default: return .nominal
        }
    }
    #endif
}

public struct AstroPowerPreferences {
    public static let didChange = Notification.Name("AstroGram.powerPreferencesDidChange")
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public subscript(option: AstroPowerOption) -> Bool {
        get { return self.defaults.bool(forKey: "AstroGram.power.\(option.rawValue)") }
        nonmutating set {
            guard self[option] != newValue else { return }
            self.defaults.set(newValue, forKey: "AstroGram.power.\(option.rawValue)")
            if self.defaults === UserDefaults.standard {
                NotificationCenter.default.post(name: Self.didChange, object: nil)
            }
        }
    }

    public func requestedFPS(thermal: AstroThermalLevel) -> Int? {
        if thermal == .critical && (self[.protectAtCriticalHeat] || self[.thermalAdaptation]) {
            return 30
        }
        if thermal == .serious && self[.thermalAdaptation] {
            return 45
        }
        return self[.cap60] ? 60 : nil
    }

    public static func boundedDisplayFPS(screen: Int, requested: Int, cap: Int) -> Int {
        return max(1, min(screen, requested, cap))
    }

    public static func callbackDuration(requested: Double, elapsed: Double, constrained: Bool) -> Double {
        return constrained ? elapsed : requested
    }

    public func allowsSpeculativeStoryLoading(inForeground: Bool, thermal: AstroThermalLevel) -> Bool {
        if thermal == .critical && self[.protectAtCriticalHeat] { return false }
        return inForeground || !self[.pauseBackgroundPreviewLoading]
    }
}
