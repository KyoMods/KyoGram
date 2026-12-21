import Foundation

public enum AstroWinterPresentation: Equatable {
    case hidden
    case still
    case animated
}

/// Geometry in chat coordinates; never depends on pixels or a wallpaper resource.
public struct AstroWallpaperEffectLayout: Equatable {
    public let size: CGSize
    public let visibleTop: CGFloat

    public init?(size: CGSize, visibleTop: CGFloat) {
        guard size.width.isFinite, size.height.isFinite, size.width >= 64, size.height >= 120,
              visibleTop.isFinite else { return nil }
        let top = max(0, visibleTop)
        guard top + 32 <= size.height else { return nil }
        self.size = size
        self.visibleTop = top
    }

    /// Accessibility / energy settings stop motion, not the user's static decoration.
    /// No layer is shown behind a lock, for a covered chat, or at critical temperature.
    public static func winterPresentation(enabled: Bool, visibleAndActive: Bool, preferStill: Bool, critical: Bool) -> AstroWinterPresentation {
        guard enabled, visibleAndActive, !critical else { return .hidden }
        return preferStill ? .still : .animated
    }

    public var garlandY: CGFloat { visibleTop + 8 }
    public var emitterY: CGFloat { visibleTop + 2 }
    public var fallSpeed: CGFloat { min(120, max(55, (size.height - emitterY) / 8)) }
    public var snowLifetime: Float { Float(min(17, max(4, (size.height - emitterY) / fallSpeed + 2))) }

    public var glowSize: CGSize {
        let span = min(880, max(150, size.width * 1.24))
        return CGSize(width: span, height: min(span, max(144, (size.height - visibleTop) * 0.88)))
    }

    public var glowStart: CGPoint {
        CGPoint(x: size.width * 0.17, y: visibleTop + (size.height - visibleTop) * 0.25)
    }

    public var glowEnd: CGPoint {
        CGPoint(x: size.width * 0.82, y: visibleTop + (size.height - visibleTop) * 0.70)
    }

    public static func luminance(_ rgb: UInt32) -> Double {
        func linear(_ channel: UInt32) -> Double {
            let c = Double(channel & 255) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb >> 16) + 0.7152 * linear(rgb >> 8) + 0.0722 * linear(rgb)
    }

    public static func glowRGB(accent: UInt32, surfaceIsDark: Bool, surfaceRGB: UInt32? = nil) -> UInt32 {
        // A black-on-black or white-on-white accent is not light. This is purely
        // decorative: a small colored contrast, not an opaque veil behind the chat.
        if let surfaceRGB {
            let channelDistance = [0, 8, 16].map { shift in
                abs(Int((accent >> shift) & 255) - Int((surfaceRGB >> shift) & 255))
            }
            if (channelDistance.max() ?? 0) < 64 {
                return surfaceIsDark ? 0x9cc8ff : 0x405589
            }
        }
        let luma = luminance(accent)
        if surfaceIsDark && luma < 0.20 { return 0x80b6ff }
        if !surfaceIsDark && luma > 0.38 { return 0x526fa9 }
        return accent & 0x00ffffff
    }
}
