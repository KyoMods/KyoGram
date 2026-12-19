import Foundation

public enum AstroAppearancePalettePreset: String, CaseIterable, Codable {
    case native, harbor, meadow, graphite, ember
}

public enum AstroAppearanceAccent: String, CaseIterable, Codable {
    case preset, blue, teal, violet, amber
}

public enum AstroAppearanceBubbleShape: String, CaseIterable, Codable {
    case preset, rounded, compact, balanced
}

public enum AstroAppearanceSenderColors: String, CaseIterable, Codable {
    case theme, soft, neutral
}

/// App-local choices only. Never contains native account appearance settings,
/// user wallpapers, profile attributes, or URLs.
public struct AstroAppearanceOptions: Codable, Equatable {
    public var preset: AstroAppearancePalettePreset
    public var accent: AstroAppearanceAccent
    public var bubbleShape: AstroAppearanceBubbleShape
    public var senderColors: AstroAppearanceSenderColors

    public init(preset: AstroAppearancePalettePreset = .native, accent: AstroAppearanceAccent = .preset, bubbleShape: AstroAppearanceBubbleShape = .preset, senderColors: AstroAppearanceSenderColors = .theme) {
        self.preset = preset
        self.accent = accent
        self.bubbleShape = bubbleShape
        self.senderColors = senderColors
    }

    /// The app's native appearance handles Increase Contrast, including custom user themes.
    public func resolved(increaseContrast: Bool) -> Self {
        return increaseContrast ? Self() : self
    }
}

public struct AstroAppearancePalette: Equatable {
    public let accent: UInt32
    public let outgoingBubble: UInt32
    public let wallpaper: UInt32
}

public struct AstroAppearanceBubbleCorners: Equatable {
    public let main: Int32
    public let auxiliary: Int32
    public let merge: Bool
}

public extension AstroAppearancePalettePreset {
    func palette(dark: Bool) -> AstroAppearancePalette? {
        switch (self, dark) {
        case (.native, _):
            return nil
        case (.harbor, false):
            return AstroAppearancePalette(accent: 0x135EA3, outgoingBubble: 0xC8E6FA, wallpaper: 0xE7F1FB)
        case (.harbor, true):
            return AstroAppearancePalette(accent: 0x8ACDFF, outgoingBubble: 0x214561, wallpaper: 0x15222F)
        case (.meadow, false):
            return AstroAppearancePalette(accent: 0x006B59, outgoingBubble: 0xD6F1DF, wallpaper: 0xEDF7EF)
        case (.meadow, true):
            return AstroAppearancePalette(accent: 0x82DCB8, outgoingBubble: 0x254A3C, wallpaper: 0x162721)
        case (.graphite, false):
            return AstroAppearancePalette(accent: 0x333C46, outgoingBubble: 0xE2E6ED, wallpaper: 0xEFF0F3)
        case (.graphite, true):
            return AstroAppearancePalette(accent: 0xD6DEE5, outgoingBubble: 0x343B44, wallpaper: 0x171C22)
        case (.ember, false):
            return AstroAppearancePalette(accent: 0x964126, outgoingBubble: 0xF9DDD0, wallpaper: 0xF9EFEA)
        case (.ember, true):
            return AstroAppearancePalette(accent: 0xFFB387, outgoingBubble: 0x593D34, wallpaper: 0x2C211F)
        }
    }

    var defaultBubbleCorners: AstroAppearanceBubbleCorners? {
        switch self {
        case .native: return nil
        case .harbor: return AstroAppearanceBubbleCorners(main: 18, auxiliary: 8, merge: true)
        case .meadow: return AstroAppearanceBubbleCorners(main: 20, auxiliary: 9, merge: true)
        case .graphite: return AstroAppearanceBubbleCorners(main: 9, auxiliary: 5, merge: false)
        case .ember: return AstroAppearanceBubbleCorners(main: 15, auxiliary: 7, merge: false)
        }
    }
}

public extension AstroAppearanceAccent {
    func color(dark: Bool) -> UInt32? {
        switch (self, dark) {
        case (.preset, _): return nil
        case (.blue, false): return 0x135EA3
        case (.blue, true): return 0x8ACDFF
        case (.teal, false): return 0x006B59
        case (.teal, true): return 0x82DCB8
        case (.violet, false): return 0x6740A4
        case (.violet, true): return 0xD0B8FF
        case (.amber, false): return 0x8C4900
        case (.amber, true): return 0xFFBF7F
        }
    }
}

public extension AstroAppearanceBubbleShape {
    func corners(preset: AstroAppearancePalettePreset) -> AstroAppearanceBubbleCorners? {
        switch self {
        case .preset: return preset.defaultBubbleCorners
        case .rounded: return AstroAppearanceBubbleCorners(main: 20, auxiliary: 10, merge: true)
        case .compact: return AstroAppearanceBubbleCorners(main: 8, auxiliary: 4, merge: false)
        case .balanced: return AstroAppearanceBubbleCorners(main: 14, auxiliary: 6, merge: false)
        }
    }
}

/// Manually selected, device-local bundles of four display choices. Names do
/// not imply a schedule or location; Night keeps the native light/dark mode.
public enum AstroAppearanceProfile: String, CaseIterable, Codable {
    case standard, work, home, night

    public var defaultOptions: AstroAppearanceOptions {
        switch self {
        case .standard: return AstroAppearanceOptions()
        case .work: return AstroAppearanceOptions(preset: .graphite, bubbleShape: .compact, senderColors: .neutral)
        case .home: return AstroAppearanceOptions(preset: .meadow, bubbleShape: .rounded, senderColors: .soft)
        case .night: return AstroAppearanceOptions(preset: .graphite, accent: .violet, bubbleShape: .balanced, senderColors: .soft)
        }
    }
}

public struct AstroAppearanceSelection: Equatable {
    public let profile: AstroAppearanceProfile
    public let options: AstroAppearanceOptions
}

public struct AstroAppearancePreferences {
    private static let key = "AstroGram.appearance.options.v1"
    private static let profilesKey = "AstroGram.appearance.profiles.v1"
    public static let didChange = Notification.Name("AstroGram.appearance.changed")

    private struct Profiles: Codable {
        var active: AstroAppearanceProfile = .standard
        var work: AstroAppearanceOptions?
        var home: AstroAppearanceOptions?
        var night: AstroAppearanceOptions?

        var customized: AstroAppearanceOptions? {
            get {
                switch self.active {
                case .standard: return nil
                case .work: return self.work
                case .home: return self.home
                case .night: return self.night
                }
            }
            set {
                switch self.active {
                case .standard: break
                case .work: self.work = newValue
                case .home: self.home = newValue
                case .night: self.night = newValue
                }
            }
        }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private var profiles: Profiles {
        guard let data = self.defaults.data(forKey: Self.profilesKey),
              let stored = try? JSONDecoder().decode(Profiles.self, from: data) else { return Profiles() }
        return stored
    }

    private func selection(in profiles: Profiles) -> AstroAppearanceSelection {
        let options: AstroAppearanceOptions
        if profiles.active == .standard {
            options = self.defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(AstroAppearanceOptions.self, from: $0) }
                ?? AstroAppearanceOptions()
        } else {
            options = profiles.customized ?? profiles.active.defaultOptions
        }
        return AstroAppearanceSelection(profile: profiles.active, options: options)
    }

    public var selection: AstroAppearanceSelection { self.selection(in: self.profiles) }

    /// The theme renderer still consumes only these four resolved options; it
    /// does not read or edit Telegram appearance settings to switch profiles.
    public var options: AstroAppearanceOptions { self.selection.options }

    public func selectProfile(_ profile: AstroAppearanceProfile) {
        var profiles = self.profiles
        guard profiles.active != profile else { return }
        profiles.active = profile
        self.save(profiles, forKey: Self.profilesKey)
    }

    /// Edit only the visible profile. Standard keeps the existing v1 key so
    /// merely trying a profile never changes the user's previous choices.
    public func setOptions(_ options: AstroAppearanceOptions) {
        var profiles = self.profiles
        guard options != self.selection(in: profiles).options else { return }
        if profiles.active == .standard {
            self.save(options, forKey: Self.key)
        } else {
            profiles.customized = options == profiles.active.defaultOptions ? nil : options
            self.save(profiles, forKey: Self.profilesKey)
        }
    }

    private func save<T: Encodable>(_ value: T, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        self.defaults.set(data, forKey: key)
        if self.defaults === UserDefaults.standard {
            NotificationCenter.default.post(name: Self.didChange, object: nil)
        }
    }
}
