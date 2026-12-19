import Foundation

public enum AstroRoundCamera: String, CaseIterable {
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

public enum AstroStoryCamera: String, CaseIterable {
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

public struct AstroMediaSettings {
    private static let roundCameraKey = "AstroGram.roundCamera"
    private static let roundLastFrontKey = "AstroGram.roundLastFrontCamera"
    private static let storyCameraKey = "AstroGram.storyCamera"
    private static let confirmCallKey = "AstroGram.confirmOutgoingCall"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var roundCamera: AstroRoundCamera {
        get { self.defaults.string(forKey: Self.roundCameraKey).flatMap(AstroRoundCamera.init(rawValue:)) ?? .front }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.roundCameraKey) }
    }

    public var roundLastUsedFront: Bool {
        get { self.defaults.object(forKey: Self.roundLastFrontKey) as? Bool ?? true }
        nonmutating set { self.defaults.set(newValue, forKey: Self.roundLastFrontKey) }
    }

    public var storyCamera: AstroStoryCamera {
        get { self.defaults.string(forKey: Self.storyCameraKey).flatMap(AstroStoryCamera.init(rawValue:)) ?? .lastUsed }
        nonmutating set { self.defaults.set(newValue.rawValue, forKey: Self.storyCameraKey) }
    }

    public var confirmOutgoingCall: Bool {
        get { self.defaults.bool(forKey: Self.confirmCallKey) }
        nonmutating set { self.defaults.set(newValue, forKey: Self.confirmCallKey) }
    }
}
