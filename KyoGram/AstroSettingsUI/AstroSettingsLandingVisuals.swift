import Foundation

/// Contrast and motion decisions for the actual KyoGram settings landing screen.
enum AstroSettingsLandingVisuals {
    struct Paint {
        let rgb: UInt32
        let alpha: Double
    }

    /// Layers are ordered back to front, just as on screen.
    static func compositeRGB(background: UInt32, layers: [Paint]) -> UInt32 {
        layers.reduce(background) { rgb, paint in
            let alpha = paint.alpha.isFinite ? min(1.0, max(0.0, paint.alpha)) : 0.0
            func channel(_ shift: UInt32) -> UInt32 {
                let below = Double((rgb >> shift) & 255)
                let above = Double((paint.rgb >> shift) & 255)
                return UInt32((below + (above - below) * alpha).rounded()) << shift
            }
            return channel(16) | channel(8) | channel(0)
        }
    }

    private static func luminance(_ rgb: UInt32) -> Double {
        func linear(_ channel: UInt32) -> Double {
            let c = Double(channel & 255) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb >> 16) + 0.7152 * linear(rgb >> 8) + 0.0722 * linear(rgb)
    }

    private static func contrast(_ ink: UInt32, _ surface: UInt32) -> Double {
        let text = luminance(ink)
        let background = luminance(surface)
        return (max(background, text) + 0.05) / (min(background, text) + 0.05)
    }

    private static func readableInk(on surface: UInt32, primary: UInt32) -> UInt32 {
        let lightInk: UInt32 = 0xebebef
        if contrast(0xffffff, surface) >= contrast(0, surface) {
            return contrast(lightInk, surface) >= 4.5 ? lightInk : 0xffffff
        } else {
            return contrast(primary, surface) >= 4.5 ? primary : 0
        }
    }

    static func outlineRGB(fill fg: UInt32, alpha amount: Double, underlay bg: UInt32, primary primaryRGB: UInt32) -> UInt32 {
        // The row is drawn over the list's grouped background. Theme files may
        // supply a translucent block fill (e.g. low-opacity white on black).
        let surface = compositeRGB(background: bg, layers: [Paint(rgb: fg, alpha: amount)])
        return readableInk(on: surface, primary: primaryRGB)
    }

    /// Keep a legible theme color, including its original alpha. Otherwise use a solid fallback.
    static func searchInkFallback(_ ink: Paint, surface: UInt32, primary: UInt32, text: Bool) -> UInt32? {
        let visibleInk = compositeRGB(background: surface, layers: [ink])
        return contrast(visibleInk, surface) < (text ? 4.5 : 3.0) ? readableInk(on: surface, primary: primary) : nil
    }

    static func animateSearch(canMove: Bool, focusChanged: Bool, idleChanged: Bool, inFlight: Bool, geometryChanged: Bool) -> Bool {
        canMove && ((focusChanged && idleChanged) || (inFlight && geometryChanged))
    }
}
