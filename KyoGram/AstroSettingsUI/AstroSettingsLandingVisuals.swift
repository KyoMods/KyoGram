import Foundation

/// Contrast and motion decisions for the actual KyoGram settings landing screen.
enum AstroSettingsLandingVisuals {
    static func outlineRGB(fill fg: UInt32, alpha amount: Double, underlay bg: UInt32, primary primaryRGB: UInt32) -> UInt32 {
        // A custom Telegram palette can use dark cells in a nominally light theme.
        // Compare concrete sRGB colors on the actual cell, not iOS appearance.
        func luminance(_ rgb: UInt32) -> Double {
            func linear(_ channel: UInt32) -> Double {
                let c = Double(channel & 255) / 255
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(rgb >> 16) + 0.7152 * linear(rgb >> 8) + 0.0722 * linear(rgb)
        }
        // The row is drawn over the list's grouped background. Theme files may
        // supply a translucent block fill (e.g. low-opacity white on black).
        func blended(_ shift: UInt32) -> UInt32 {
            let from = Double((bg >> shift) & 255)
            let to = Double((fg >> shift) & 255)
            return UInt32((from + (to - from) * amount).rounded()) << shift
        }
        let surface = luminance(blended(16) | blended(8) | blended(0))
        func contrast(_ rgb: UInt32) -> Double {
            let ink = luminance(rgb)
            return (max(surface, ink) + 0.05) / (min(surface, ink) + 0.05)
        }
        let lightInk: UInt32 = 0xebebef
        if contrast(0xffffff) >= contrast(0) {
            return contrast(lightInk) >= 4.5 ? lightInk : 0xffffff
        } else {
            return contrast(primaryRGB) >= 4.5 ? primaryRGB : 0
        }
    }

    static func animateSearch(canMove: Bool, focusChanged: Bool, idleChanged: Bool, inFlight: Bool, geometryChanged: Bool) -> Bool {
        canMove && ((focusChanged && idleChanged) || (inFlight && geometryChanged))
    }
}
