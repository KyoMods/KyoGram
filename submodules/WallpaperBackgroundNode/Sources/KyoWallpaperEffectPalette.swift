import AstroSettings
import TelegramCore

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
    return AstroWallpaperEffectPalette.Input(accent: accent, themeIsDark: themeIsDark, surfaceColors: colors)
}
