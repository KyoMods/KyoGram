import Foundation
import AstroSettings
import TelegramCore

// Shared with the actual black dim layer. Pattern intensity controls pattern
// blending, not photo dimming, and light themes never add this overlay.
func kyoWallpaperPhotoDimOpacity(wallpaper: TelegramWallpaper, themeIsDark: Bool) -> CGFloat {
    guard themeIsDark else { return 0 }
    let intensity: Int32?
    switch wallpaper {
    case let .image(_, settings): intensity = settings.intensity
    case let .file(file) where !file.isPattern: intensity = file.settings.intensity
    default: return 0
    }
    return CGFloat(min(100, max(0, intensity ?? 0))) / 100
}

/// Both the halo around a message and the glow behind the chat sit over the
/// displayed wallpaper, not a single gradient stop or a pattern's raw colors.
public func kyoWallpaperEffectPaletteInput(wallpaper: TelegramWallpaper, accent: UInt32, themeIsDark: Bool) -> AstroWallpaperEffectPalette.Input {
    let colors: [UInt32]
    switch wallpaper {
    case let .color(rgb):
        colors = [rgb]
    case let .gradient(value):
        colors = value.colors
    case let .file(value) where value.isPattern:
        colors = AstroWallpaperEffectPalette.displayedPatternStops(value.settings.colors, intensity: value.settings.intensity)
    default:
        colors = []
    }
    return AstroWallpaperEffectPalette.Input(
        accent: accent, themeIsDark: themeIsDark, surfaceColors: colors,
        photoDimOpacity: kyoWallpaperPhotoDimOpacity(wallpaper: wallpaper, themeIsDark: themeIsDark)
    )
}

public extension AstroWallpaperEffectPalette.Input {
    func resolve(wallpaperStats: WallpaperContentStats?) -> AstroWallpaperEffectPalette {
        return self.resolve(contentIsDark: wallpaperStats?.isDark, photoBrightness: wallpaperStats?.photoBrightness, flatPhotoRGB: wallpaperStats?.flatPhotoRGB)
    }
}
