import Foundation
import UIKit
import KyoSettings
import SwiftSignalKit
import TelegramUIPreferences
import TelegramCore
import TelegramPresentationData

/// Maps local presets to the existing renderer's inputs without changing the saved Telegram theme,
/// wallpaper settings, font preferences, cloud configuration, or automatic night schedule.
struct KyoAppearancePresentation: Equatable {
    var options: KyoAppearanceOptions

    static func current() -> Self {
        return Self(options: KyoAppearancePreferences().options.resolved(increaseContrast: UIAccessibility.isDarkerSystemColorsEnabled))
    }

    var transform: PresentationAppearanceTransform {
        PresentationAppearanceTransform(settings: self.apply(to:), presentation: self.render)
    }

    static func transforms() -> Signal<PresentationAppearanceTransform, NoError> {
        let signal = Signal<KyoAppearancePresentation, NoError> { subscriber in
            let names: [Notification.Name] = [KyoAppearancePreferences.didChange, UIAccessibility.darkerSystemColorsStatusDidChangeNotification]
            let observers = names.map { name in
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                    subscriber.putNext(Self.current())
                }
            }
            Queue.mainQueue().async {
                subscriber.putNext(Self.current())
            }
            return ActionDisposable {
                for observer in observers {
                    NotificationCenter.default.removeObserver(observer)
                }
            }
        }
        return signal
        |> distinctUntilChanged
        |> map { snapshot in
            return snapshot.transform
        }
    }

    private func darkVariant(_ reference: PresentationThemeReference, in settings: PresentationThemeSettings) -> Bool? {
        switch reference {
        case .builtin(.day), .builtin(.dayClassic), .builtin(.neutral): return false
        case .builtin(.night), .builtin(.nightAccent), .builtin(.neutralNight): return true
        case .local:
            // A file-built theme can be dark regardless of a saved preference. Do not guess.
            return nil
        case let .cloud(cloud):
            guard let variants = cloud.theme.settings, let first = variants.first else { return nil }
            let preferred = settings.themePreferredBaseTheme[reference.index]
            let matching = variants.first { candidate in
                candidate.baseTheme == preferred
            }
            let base = matching?.baseTheme ?? first.baseTheme
            return base == .night || base == .tinted
        }
    }

    private func theme(for preset: KyoAppearancePalettePreset, dark: Bool) -> PresentationThemeReference {
        switch (preset, dark) {
        case (.meadow, false): return .builtin(.dayClassic)
        case (.harbor, false), (.graphite, false), (.ember, false): return .builtin(.day)
        case (.meadow, true), (.ember, true): return .builtin(.nightAccent)
        default: return .builtin(.night)
        }
    }

    func apply(to native: PresentationThemeSettings) -> PresentationThemeSettings {
        guard self.options != KyoAppearanceOptions() else { return native }
        // Detailed styles decorate the resolved native theme, after day/night
        // and wallpaper selection. Never substitute or rewrite a user's theme.
        if self.options.preset.detailedTheme(dark: false) != nil { return native }
        var result = native
        let primaryVariant = self.darkVariant(native.theme, in: native)
        let automaticVariantKnown = self.darkVariant(native.automaticThemeSwitchSetting.theme, in: native) != nil
        // Explicit bubble shape overrides are independent of any palette selected.
        let bubblePreset: KyoAppearancePalettePreset = primaryVariant == nil ? .native : self.options.preset
        if let corners = self.options.bubbleShape.corners(preset: bubblePreset) {
            result.chatBubbleSettings.mainRadius = corners.main
            result.chatBubbleSettings.auxiliaryRadius = corners.auxiliary
            result.chatBubbleSettings.mergeBubbleCorners = corners.merge
        }

        if self.options.preset != .native {
            if let primaryVariant {
                result.theme = self.theme(for: self.options.preset, dark: primaryVariant)
            }
            if automaticVariantKnown {
                result.automaticThemeSwitchSetting.theme = self.theme(for: self.options.preset, dark: true)
            }
        }

        let references = [result.theme, result.automaticThemeSwitchSetting.theme]
        for reference in references {
            // Avoid recoloring a user-installed or cloud theme when no Kyo preset was selected.
            guard case .builtin = reference, let dark = self.darkVariant(reference, in: native) else { continue }
            let palette = self.options.preset.palette(dark: dark)
            guard let accent = self.options.accent.color(dark: dark) ?? palette?.accent else { continue }
            let previousAccent = native.themeSpecificAccentColors[reference.index]
            let bubbleColors = palette.map { [$0.outgoingBubble] } ?? previousAccent?.bubbleColors ?? []
            let wallpaper = palette.map { TelegramWallpaper.color($0.wallpaper) }
            let effective = PresentationThemeAccentColor(index: 270_001, baseColor: .custom, accentColor: accent, bubbleColors: bubbleColors, wallpaper: wallpaper ?? previousAccent?.wallpaper)
            result.themeSpecificAccentColors[reference.index] = effective
            let savedWallpaper = native.themeSpecificChatWallpapers[coloredThemeIndex(reference: reference, accentColor: previousAccent)] ?? native.themeSpecificChatWallpapers[reference.index]
            let keepsPersonalWallpaper: Bool
            if case .image = savedWallpaper {
                keepsPersonalWallpaper = true
            } else if case let .file(file) = savedWallpaper, !file.isPattern {
                keepsPersonalWallpaper = true
            } else {
                keepsPersonalWallpaper = false
            }
            if keepsPersonalWallpaper, let savedWallpaper {
                result.themeSpecificChatWallpapers[coloredThemeIndex(reference: reference, accentColor: effective)] = savedWallpaper
            } else if let wallpaper {
                result.themeSpecificChatWallpapers[coloredThemeIndex(reference: reference, accentColor: effective)] = wallpaper
            } else if let savedWallpaper {
                // In accent-only mode, retain the native wallpaper even if keyed to its old accent.
                result.themeSpecificChatWallpapers[coloredThemeIndex(reference: reference, accentColor: effective)] = savedWallpaper
            }
        }
        return result
    }
}
