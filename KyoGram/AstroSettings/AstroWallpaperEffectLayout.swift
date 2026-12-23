import Foundation

public enum AstroWallpaperEffectPresentation: Equatable {
    case hidden
    case still
    case animated
}

public typealias AstroWinterPresentation = AstroWallpaperEffectPresentation

/// Time spent in the static accessibility/energy fallback is not part of the
/// glow's animation clock. Use time in the glow layer's coordinate system.
public struct AstroWallpaperGlowClock {
    public static let driftDuration: TimeInterval = 6.5
    private var runningSince: TimeInterval?
    private var frozenPhase: TimeInterval = 0

    public init() {}

    public mutating func pause(at time: TimeInterval) {
        guard let runningSince = self.runningSince else { return }
        // The Core Animation sweep autoreverses, so the return leg belongs
        // to the same phase. Subtract complete round trips only.
        let cycle = Self.driftDuration * 2
        self.frozenPhase = max(0, time - runningSince).truncatingRemainder(dividingBy: cycle)
        self.runningSince = nil
    }

    public mutating func animationBeginTime(at time: TimeInterval) -> TimeInterval {
        if let runningSince = self.runningSince {
            return runningSince
        }
        let start = time - self.frozenPhase
        self.runningSince = start
        return start
    }
}

/// Retain the drift phase when the pinned header, size or orientation changes.
public struct AstroWallpaperGlowPlayback {
    private var clock = AstroWallpaperGlowClock()
    private var layout: AstroWallpaperEffectLayout?
    private var mode: AstroWallpaperEffectPresentation?
    private var frozenFraction: CGFloat = 0

    public init() {}

    public func matches(layout: AstroWallpaperEffectLayout, mode: AstroWallpaperEffectPresentation) -> Bool {
        return self.layout == layout && self.mode == mode
    }

    public mutating func update(layout: AstroWallpaperEffectLayout, mode: AstroWallpaperEffectPresentation,
                                time: TimeInterval, presentedPosition: CGPoint?) -> (position: CGPoint, animationBeginTime: TimeInterval?) {
        guard mode != .hidden else {
            self = Self()
            return (layout.glowStart, nil)
        }
        if mode == .still && self.mode == .animated {
            if let previous = self.layout, let point = presentedPosition, point.x.isFinite {
                // Capture the eased visible position on the OLD path, not its raw time fraction.
                // Eligible layouts have positive width and distinct endpoints.
                self.frozenFraction = min(1, max(0, (point.x - previous.glowStart.x) / (previous.glowEnd.x - previous.glowStart.x)))
                self.clock.pause(at: time)
            } else {
                // No displayed frame yet (e.g. power changed before first display).
                self.frozenFraction = 0
                self.clock = AstroWallpaperGlowClock()
            }
        }
        self.layout = layout
        self.mode = mode
        if mode == .animated {
            return (layout.glowStart, self.clock.animationBeginTime(at: time))
        }
        let start = layout.glowStart, end = layout.glowEnd
        return (CGPoint(x: start.x + (end.x - start.x) * self.frozenFraction,
                        y: start.y + (end.y - start.y) * self.frozenFraction), nil)
    }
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

    /// Saving energy or reducing motion stops the drift, not the selected color.
    /// Unlike snow, this translucent wash must disappear for users who opt out
    /// of transparency or request stronger contrast behind their messages.
    public static func glowPresentation(enabled: Bool, visibleAndActive: Bool, preferStill: Bool, suppressTint: Bool, critical: Bool) -> AstroWallpaperEffectPresentation {
        guard enabled, visibleAndActive, !suppressTint, !critical else { return .hidden }
        return preferStill ? .still : .animated
    }

    /// The ornaments render over eligible message space only. The underlying
    /// wallpaper and slow glow retain their own full-screen layout.
    public static func ornamentViewport(size: CGSize, visibleTop: CGFloat, visibleBottom: CGFloat,
                                        topWallpaperOverlayBottom: CGFloat? = nil) -> CGRect? {
        guard let layout = Self(size: size, visibleTop: visibleTop), visibleBottom.isFinite else { return nil }
        let bottom = min(size.height, visibleBottom)
        let minimumHeight: CGFloat = 32
        guard bottom - layout.visibleTop >= minimumHeight else { return nil }
        // The native navigation fade composites a copy of the wallpaper on top of
        // history. Keep lamps clear of that copy without making a short strip
        // disappear as the keyboard grows. Never place ornaments behind controls.
        var top = layout.visibleTop
        if let overlayBottom = topWallpaperOverlayBottom, overlayBottom.isFinite {
            top = max(top, min(overlayBottom, bottom - minimumHeight))
        }
        return CGRect(x: 0, y: top, width: size.width, height: bottom - top)
    }

    /// Keep falling shapes subdued over rows, but faint dark-on-white flakes
    /// need more coverage than bright flakes over a dark wallpaper.
    public static func snowCenterOpacity(surfaceIsDark: Bool) -> CGFloat {
        return surfaceIsDark ? 0.34 : 0.44
    }

    public var garlandY: CGFloat { visibleTop + 8 }
    public var emitterY: CGFloat { visibleTop + 2 }
    public var fallSpeed: CGFloat { min(120, max(55, (size.height - emitterY) / 8)) }
    public var snowLifetime: Float { Float(min(17, max(4, (size.height - emitterY) / fallSpeed + 2))) }

    /// The keyboard crops this field rather than redistributing it. Keep two
    /// edge flakes in even the shortest eligible strip below a pinned header.
    public var stillSnowFrames: [CGRect] {
        let travel = size.height - emitterY - 10
        return (0 ..< 20).map { i in
            let diameter: CGFloat = i.isMultiple(of: 3) ? 3.8 : 2.8
            let position: (x: CGFloat, y: CGFloat)
            switch i {
            case 0: position = (0.045, visibleTop + 16)
            case 1: position = (0.95, visibleTop + 24)
            default:
                position = (CGFloat((i * 43 + 3) % 101) / 100,
                            emitterY + 6 + travel * CGFloat((i * 59 + 13) % 101) / 100)
            }
            return CGRect(x: (size.width - diameter) * position.x, y: position.y,
                          width: diameter, height: diameter)
        }
    }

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
        return glowRGB(accent: accent, surfaceIsDark: surfaceIsDark, surfaceColors: surfaceRGB.map { [$0] } ?? [])
    }

    /// Check every declared color stop. In a Telegram gradient the first color
    /// alone doesn't describe the part of the chat the moving glow crosses.
    public static func glowRGB(accent: UInt32, surfaceIsDark: Bool, surfaceColors: [UInt32]) -> UInt32 {
        func separation(_ ink: UInt32) -> Int {
            // The wallpaper renderer paints an actual linear RGB ramp for two stops.
            if surfaceColors.count == 2, surfaceColors[0] != surfaceColors[1] {
                return separationFromRamp(ink, start: surfaceColors[0], end: surfaceColors[1])
            }
            var worst = 255
            for stop in surfaceColors {
                let red = abs(Int((ink >> 16) & 255) - Int((stop >> 16) & 255))
                let green = abs(Int((ink >> 8) & 255) - Int((stop >> 8) & 255))
                let blue = abs(Int(ink & 255) - Int(stop & 255))
                worst = min(worst, max(red, green, blue))
            }
            return worst
        }
        let luma = luminance(accent)
        let ink: UInt32
        if surfaceIsDark && luma < 0.20 { ink = 0x80b6ff }
        else if !surfaceIsDark && luma > 0.38 { ink = 0x526fa9 }
        else { ink = accent & 0x00ffffff }
        guard separation(ink) < 64 else { return ink }

        // Pick the clearest of a small number of gentle alternatives; only
        // change hue if the user's own accent would disappear.
        let alternatives: [UInt32] = surfaceIsDark
            ? [0x9cc8ff, 0xffc7a6, 0xc3abea]
            : [0x405589, 0x834649, 0x3c725a]
        var chosen = ink
        var distance = separation(ink)
        for candidate in alternatives {
            let score = separation(candidate)
            if score > distance { chosen = candidate; distance = score }
        }
        if distance < 64, surfaceColors.count == 2 {
            // All the gentle swatches may run close to the gray axis. Only then
            // try a more saturated accent that stays apart even near mid-gray.
            let vivid: UInt32 = surfaceIsDark ? 0x54b8ff : 0x246dbb
            if separation(vivid) > distance { chosen = vivid }
        }
        return chosen
    }

    /// Smallest maximum-channel distance to any color of a two-stop gradient.
    /// Each channel allows an interval of positions t on the ramp at a given
    /// tolerance. All three intervals and [0, 1] must intersect. Axis gaps
    /// enforce the endpoints; each pair gives the tolerance for their intervals
    /// to touch. Three pairs suffice, with no sampling or allocation per row.
    private static func separationFromRamp(_ color: UInt32, start: UInt32, end: UInt32) -> Int {
        func channel(_ shift: Int) -> (p: Int, delta: Int) {
            let a = Int((start >> shift) & 255)
            return (Int((color >> shift) & 255) - a, Int((end >> shift) & 255) - a)
        }
        let r = channel(16), g = channel(8), b = channel(0)
        func axisGap(_ c: (p: Int, delta: Int)) -> Int {
            max(0, min(0, c.delta) - c.p, c.p - max(0, c.delta))
        }
        func pairGap(_ x: (p: Int, delta: Int), _ y: (p: Int, delta: Int)) -> Int {
            let span = abs(x.delta) + abs(y.delta)
            guard span > 0 else { return 0 }
            return abs(x.p * y.delta - y.p * x.delta) / span
        }
        return max(axisGap(r), axisGap(g), axisGap(b), pairGap(r, g), pairGap(g, b), pairGap(b, r))
    }
}

/// The decoration palette can be reapplied when an open chat's wallpaper image
/// arrives, without requiring a new layout, wallpaper value or theme change.
public struct AstroWallpaperEffectPalette: Equatable {
    public let isDark: Bool
    public let glowRGB: UInt32

    public struct Input: Equatable {
        private let accent: UInt32
        private let themeIsDark: Bool
        private let surfaceColors: [UInt32]

        private let photoDimOpacity: CGFloat

        public init(accent: UInt32, themeIsDark: Bool, surfaceColors: [UInt32], photoDimOpacity: CGFloat = 0) {
            self.accent = accent
            self.themeIsDark = themeIsDark
            self.surfaceColors = surfaceColors
            self.photoDimOpacity = photoDimOpacity
        }

        public func resolve(contentIsDark: Bool?, photoBrightness: CGFloat? = nil, flatPhotoRGB: UInt32? = nil) -> AstroWallpaperEffectPalette {
            let isDark: Bool
            if self.surfaceColors.isEmpty {
                if self.photoDimOpacity > 0, let photoBrightness {
                    // Photo stats describe the original pixels, below the black dim layer.
                    isDark = photoBrightness * (1 - self.photoDimOpacity) <= 0.55
                } else if self.photoDimOpacity >= 0.45 {
                    // Even a white photo is dark behind this much black; works before decoding.
                    isDark = true
                } else {
                    isDark = contentIsDark ?? self.themeIsDark
                }
            } else {
                let luma = self.surfaceColors.map(AstroWallpaperEffectLayout.luminance).reduce(0, +)
                isDark = luma / Double(self.surfaceColors.count) < 0.34
            }
            let glowSurfaces: [UInt32]
            if self.surfaceColors.isEmpty, let flatPhotoRGB {
                // A uniform photo is as capable of hiding a same-color wash as a
                // declared color wallpaper. Compare against its *displayed* color.
                let brightness = min(1, max(0, 1 - self.photoDimOpacity))
                func component(_ shift: Int) -> UInt32 {
                    return UInt32((CGFloat((flatPhotoRGB >> shift) & 255) * brightness).rounded()) << shift
                }
                glowSurfaces = [component(16) | component(8) | component(0)]
            } else {
                glowSurfaces = self.surfaceColors
            }
            return AstroWallpaperEffectPalette(
                isDark: isDark,
                glowRGB: AstroWallpaperEffectLayout.glowRGB(
                    accent: self.accent,
                    surfaceIsDark: isDark,
                    surfaceColors: glowSurfaces
                )
            )
        }
    }

    /// The wallpaper node draws inverted patterns on black and gives the color
    /// layer |intensity|/100 opacity. Compare the glow to the displayed stops.
    public static func displayedPatternStops(_ colors: [UInt32], intensity: Int32?) -> [UInt32] {
        guard let intensity, intensity < 0 else { return colors }
        let factor = UInt32(min(100, -Int64(intensity)))
        return colors.map { color in
            var displayed: UInt32 = 0
            for shift in [0, 8, 16] {
                let channel = ((color >> shift) & 255) * factor
                displayed |= ((channel + 50) / 100) << shift
            }
            return displayed
        }
    }
}
