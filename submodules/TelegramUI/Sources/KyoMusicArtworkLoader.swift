import Foundation
import UIKit

// KYOGRAM: Artwork palette extraction, online cover art lookup (iTunes / Deezer),
// and Apple Music-style animated multi-disc color flow backdrop layer.

final class KyoMusicArtworkPalette {
    let flowColors: [UIColor]
    let accentColor: UIColor
    let baseColor: UIColor

    init(flowColors: [UIColor], accentColor: UIColor, baseColor: UIColor) {
        self.flowColors = flowColors
        self.accentColor = accentColor
        self.baseColor = baseColor
    }

    static var defaultAmbient: KyoMusicArtworkPalette {
        let colors: [UIColor] = [
            UIColor(red: 0.14, green: 0.16, blue: 0.28, alpha: 1.0),
            UIColor(red: 0.20, green: 0.13, blue: 0.26, alpha: 1.0),
            UIColor(red: 0.11, green: 0.19, blue: 0.27, alpha: 1.0),
            UIColor(red: 0.18, green: 0.15, blue: 0.24, alpha: 1.0),
            UIColor(red: 0.10, green: 0.11, blue: 0.17, alpha: 1.0)
        ]
        return KyoMusicArtworkPalette(
            flowColors: colors,
            accentColor: UIColor(white: 0.94, alpha: 1.0),
            baseColor: UIColor(red: 0.06, green: 0.07, blue: 0.11, alpha: 1.0)
        )
    }

    private static let sampleSize = 64
    private static let luminanceMin: CGFloat = 0.055
    private static let luminanceMax: CGFloat = 0.18
    private static let contrastMax: CGFloat = 0.095
    private static let saturationLift: CGFloat = 1.38
    private static let saturationMax: CGFloat = 0.92
    private static let maxLift: CGFloat = 6.5

    private static func toLinear(_ c: CGFloat) -> CGFloat {
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    private static func toEncoded(_ c: CGFloat) -> CGFloat {
        return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055
    }

    private static func dominantLinearRGB(
        pixels: UnsafePointer<UInt8>,
        x0: Int,
        y0: Int,
        x1: Int,
        y1: Int
    ) -> (CGFloat, CGFloat, CGFloat)? {
        let binCount = 512
        var sumR = [Double](repeating: 0.0, count: binCount)
        var sumG = [Double](repeating: 0.0, count: binCount)
        var sumB = [Double](repeating: 0.0, count: binCount)
        var scores = [Double](repeating: 0.0, count: binCount)
        var counts = [Int](repeating: 0, count: binCount)

        let side = self.sampleSize
        for y in y0..<y1 {
            let rowBase = y * side
            for x in x0..<x1 {
                let offset = (rowBase + x) * 4
                let a = pixels[offset + 3]
                if a < 128 { continue }
                let r = pixels[offset]
                let g = pixels[offset + 1]
                let b = pixels[offset + 2]
                let bin = (Int(r >> 5) << 6) | (Int(g >> 5) << 3) | Int(b >> 5)
                let high = Double(max(r, max(g, b))) / 255.0
                let low = Double(min(r, min(g, b))) / 255.0
                let sat = high > 0.0 ? (high - low) / high : 0.0
                let darkPenalty = high < 0.12 ? 0.3 : 1.0
                let brightPenalty = low > 0.88 ? 0.3 : 1.0
                scores[bin] += (0.25 + sat) * darkPenalty * brightPenalty
                counts[bin] += 1
                sumR[bin] += Double(self.toLinear(CGFloat(r) / 255.0))
                sumG[bin] += Double(self.toLinear(CGFloat(g) / 255.0))
                sumB[bin] += Double(self.toLinear(CGFloat(b) / 255.0))
            }
        }

        var best = 0
        for idx in 1..<binCount {
            if scores[idx] > scores[best] {
                best = idx
            }
        }
        guard counts[best] > 0 else { return nil }
        let denom = Double(counts[best])
        return (CGFloat(sumR[best] / denom), CGFloat(sumG[best] / denom), CGFloat(sumB[best] / denom))
    }

    private static func flowColor(from linear: (CGFloat, CGFloat, CGFloat), ceiling: CGFloat) -> UIColor {
        var r = self.toEncoded(linear.0)
        var g = self.toEncoded(linear.1)
        var b = self.toEncoded(linear.2)
        var h: CGFloat = 0.0
        var s: CGFloat = 0.0
        var v: CGFloat = 0.0
        var a: CGFloat = 1.0
        _ = UIColor(red: r, green: g, blue: b, alpha: 1.0).getHue(&h, saturation: &s, brightness: &v, alpha: &a)
        let boostedS = min(self.saturationMax, max(s, s * self.saturationLift))
        _ = UIColor(hue: h, saturation: boostedS, brightness: v, alpha: 1.0).getRed(&r, green: &g, blue: &b, alpha: &a)

        let lr = self.toLinear(r)
        let lg = self.toLinear(g)
        let lb = self.toLinear(b)
        let lum = 0.2126 * lr + 0.7152 * lg + 0.0722 * lb
        var scale: CGFloat = 1.0
        if lum > ceiling {
            scale = ceiling / lum
        } else if lum > 0.0 && lum < self.luminanceMin {
            scale = min(self.maxLift, self.luminanceMin / lum)
        }
        return UIColor(
            red: self.toEncoded(min(1.0, lr * scale)),
            green: self.toEncoded(min(1.0, lg * scale)),
            blue: self.toEncoded(min(1.0, lb * scale)),
            alpha: 1.0
        )
    }

    static func extract(from image: UIImage, darkerSystemColors: Bool) -> KyoMusicArtworkPalette {
        guard let cgImage = image.cgImage,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
            return self.defaultAmbient
        }
        let side = self.sampleSize
        var buffer = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = buffer.withUnsafeMutableBytes { rawBuffer -> Bool in
            guard let baseAddress = rawBuffer.baseAddress,
                  let ctx = CGContext(
                    data: baseAddress,
                    width: side,
                    height: side,
                    bitsPerComponent: 8,
                    bytesPerRow: side * 4,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                return false
            }
            ctx.interpolationQuality = .medium
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return self.defaultAmbient }

        let ceiling = darkerSystemColors ? self.contrastMax : self.luminanceMax
        let half = side / 2
        let regions: [(Int, Int, Int, Int)] = [
            (0, 0, half, half),
            (half, 0, side, half),
            (0, half, half, side),
            (half, half, side, side),
            (0, 0, side, side)
        ]

        let fallbackMain = UIColor(red: 0.16, green: 0.15, blue: 0.20, alpha: 1.0)
        var flowColors: [UIColor] = []
        flowColors.reserveCapacity(5)
        var accent = UIColor(white: 0.94, alpha: 1.0)

        buffer.withUnsafeBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return }
            for (x0, y0, x1, y1) in regions {
                if let linear = self.dominantLinearRGB(pixels: base, x0: x0, y0: y0, x1: x1, y1: y1) {
                    flowColors.append(self.flowColor(from: linear, ceiling: ceiling))
                } else {
                    flowColors.append(fallbackMain)
                }
            }
            if let whole = self.dominantLinearRGB(pixels: base, x0: 0, y0: 0, x1: side, y1: side) {
                let r = self.toEncoded(whole.0)
                let g = self.toEncoded(whole.1)
                let b = self.toEncoded(whole.2)
                var h: CGFloat = 0.0
                var s: CGFloat = 0.0
                var v: CGFloat = 0.0
                var a: CGFloat = 1.0
                _ = UIColor(red: r, green: g, blue: b, alpha: 1.0).getHue(&h, saturation: &s, brightness: &v, alpha: &a)
                if s > 0.12 {
                    accent = UIColor(
                        hue: h,
                        saturation: max(0.55, min(0.95, s * 1.2)),
                        brightness: max(0.76, min(1.0, v * 1.25)),
                        alpha: 1.0
                    )
                }
            }
        }

        guard flowColors.count == 5 else { return self.defaultAmbient }
        return KyoMusicArtworkPalette(flowColors: flowColors, accentColor: accent, baseColor: flowColors[4])
    }
}

// MARK: - Online Artwork Lookup & Cache

final class KyoMusicArtworkLoader {
    static let shared = KyoMusicArtworkLoader()

    private static let maxDiskFiles = 120
    private static let diskTTL: TimeInterval = 14 * 24 * 60 * 60

    private let imageCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 48
        return cache
    }()
    private let paletteCache: NSCache<NSString, KyoMusicArtworkPalette> = {
        let cache = NSCache<NSString, KyoMusicArtworkPalette>()
        cache.countLimit = 64
        return cache
    }()
    private var missedKeys = Set<String>()
    private let paletteQueue = DispatchQueue(label: "app.kyogram.artwork.palette", qos: .userInitiated)
    private let diskQueue = DispatchQueue(label: "app.kyogram.artwork.disk", qos: .utility)
    private let session: URLSession
    private let cacheDirectory: URL?

    private var activeToken: UUID?
    private var activeTask: URLSessionDataTask?

    private init() {
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 6.0
        config.timeoutIntervalForResource = 12.0
        self.session = URLSession(configuration: config)
        if let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            self.cacheDirectory = caches.appendingPathComponent("KyoArtworkCache", isDirectory: true)
        } else {
            self.cacheDirectory = nil
        }
    }

    func cachedPalette(forKey key: String) -> KyoMusicArtworkPalette? {
        return self.paletteCache.object(forKey: key as NSString)
    }

    func extractPalette(
        for image: UIImage,
        cacheKey: String,
        completion: @escaping (KyoMusicArtworkPalette) -> Void
    ) {
        if let cached = self.paletteCache.object(forKey: cacheKey as NSString) {
            completion(cached)
            return
        }
        let darkerColors = UIAccessibility.isDarkerSystemColorsEnabled
        self.paletteQueue.async { [weak self] in
            let palette = KyoMusicArtworkPalette.extract(from: image, darkerSystemColors: darkerColors)
            self?.paletteCache.setObject(palette, forKey: cacheKey as NSString)
            DispatchQueue.main.async {
                completion(palette)
            }
        }
    }

    func cancelActiveLookup() {
        self.activeToken = nil
        self.activeTask?.cancel()
        self.activeTask = nil
    }

    @discardableResult
    func lookupArtwork(
        trackKey: String,
        title: String?,
        artist: String?,
        completion: @escaping (UIImage?, KyoMusicArtworkPalette?) -> Void
    ) -> UUID {
        self.cancelActiveLookup()
        let token = UUID()
        let cleanTitle = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanArtist = (artist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trackKey.isEmpty, !cleanTitle.isEmpty else {
            completion(nil, nil)
            return token
        }

        let nsKey = trackKey as NSString
        if let cachedImage = self.imageCache.object(forKey: nsKey) {
            if let cachedPalette = self.paletteCache.object(forKey: nsKey) {
                completion(cachedImage, cachedPalette)
            } else {
                self.extractPalette(for: cachedImage, cacheKey: trackKey) { palette in
                    completion(cachedImage, palette)
                }
            }
            return token
        }

        if self.missedKeys.contains(trackKey) {
            completion(nil, nil)
            return token
        }

        self.activeToken = token
        let darkerColors = UIAccessibility.isDarkerSystemColorsEnabled

        // Try disk cache first.
        self.readDiskImage(for: trackKey) { [weak self] diskImage in
            guard let self else { return }
            if let diskImage {
                let palette = KyoMusicArtworkPalette.extract(from: diskImage, darkerSystemColors: darkerColors)
                self.imageCache.setObject(diskImage, forKey: nsKey)
                self.paletteCache.setObject(palette, forKey: nsKey)
                DispatchQueue.main.async {
                    guard self.activeToken == token else { return }
                    self.activeToken = nil
                    completion(diskImage, palette)
                }
                return
            }

            DispatchQueue.main.async {
                guard self.activeToken == token else { return }
                let rawQuery = KyoLyricsQuery(trackKey: trackKey, title: cleanTitle, artist: cleanArtist)
                let candidates = KyoLyricsTitleNormalizer.candidateQueries(for: rawQuery)
                let primary = candidates.first ?? rawQuery
                self.searchITunes(
                    title: primary.title,
                    artist: primary.artist,
                    trackKey: trackKey,
                    token: token,
                    darkerColors: darkerColors,
                    completion: completion
                )
            }
        }

        return token
    }

    private func searchITunes(
        title: String,
        artist: String,
        trackKey: String,
        token: UUID,
        darkerColors: Bool,
        completion: @escaping (UIImage?, KyoMusicArtworkPalette?) -> Void
    ) {
        let term = artist.isEmpty ? title : "\(artist) \(title)"
        guard var components = URLComponents(string: "https://itunes.apple.com/search") else {
            self.searchDeezer(title: title, artist: artist, trackKey: trackKey, token: token, darkerColors: darkerColors, completion: completion)
            return
        }
        components.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "6")
        ]
        guard let url = components.url else {
            self.searchDeezer(title: title, artist: artist, trackKey: trackKey, token: token, darkerColors: darkerColors, completion: completion)
            return
        }

        let task = self.session.dataTask(with: url) { [weak self] data, _, error in
            guard let self else { return }
            var foundURL: URL?
            if error == nil, let data,
               let root = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
               let results = root["results"] as? [[String: Any]] {
                foundURL = self.bestITunesArtworkURL(from: results, targetTitle: title, targetArtist: artist)
            }

            DispatchQueue.main.async {
                guard self.activeToken == token else { return }
                if let artworkURL = foundURL {
                    self.downloadImage(from: artworkURL, trackKey: trackKey, token: token, darkerColors: darkerColors) { [weak self] image, palette in
                        guard let self, self.activeToken == token else { return }
                        if let image {
                            self.activeToken = nil
                            completion(image, palette)
                        } else {
                            self.searchDeezer(title: title, artist: artist, trackKey: trackKey, token: token, darkerColors: darkerColors, completion: completion)
                        }
                    }
                } else {
                    self.searchDeezer(title: title, artist: artist, trackKey: trackKey, token: token, darkerColors: darkerColors, completion: completion)
                }
            }
        }
        self.activeTask = task
        task.resume()
    }

    private func searchDeezer(
        title: String,
        artist: String,
        trackKey: String,
        token: UUID,
        darkerColors: Bool,
        completion: @escaping (UIImage?, KyoMusicArtworkPalette?) -> Void
    ) {
        let queryValue = artist.isEmpty ? title : "\(artist) \(title)"
        guard var components = URLComponents(string: "https://api.deezer.com/search") else {
            self.finishMiss(trackKey: trackKey, token: token, completion: completion)
            return
        }
        components.queryItems = [
            URLQueryItem(name: "q", value: queryValue),
            URLQueryItem(name: "limit", value: "6")
        ]
        guard let url = components.url else {
            self.finishMiss(trackKey: trackKey, token: token, completion: completion)
            return
        }

        let task = self.session.dataTask(with: url) { [weak self] data, _, error in
            guard let self else { return }
            var foundURL: URL?
            if error == nil, let data,
               let root = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
               let results = root["data"] as? [[String: Any]] {
                foundURL = self.bestDeezerArtworkURL(from: results, targetTitle: title, targetArtist: artist)
            }

            DispatchQueue.main.async {
                guard self.activeToken == token else { return }
                if let artworkURL = foundURL {
                    self.downloadImage(from: artworkURL, trackKey: trackKey, token: token, darkerColors: darkerColors) { [weak self] image, palette in
                        guard let self, self.activeToken == token else { return }
                        if let image {
                            self.activeToken = nil
                            completion(image, palette)
                        } else {
                            self.finishMiss(trackKey: trackKey, token: token, completion: completion)
                        }
                    }
                } else {
                    self.finishMiss(trackKey: trackKey, token: token, completion: completion)
                }
            }
        }
        self.activeTask = task
        task.resume()
    }

    private func finishMiss(
        trackKey: String,
        token: UUID,
        completion: @escaping (UIImage?, KyoMusicArtworkPalette?) -> Void
    ) {
        guard self.activeToken == token else { return }
        self.activeToken = nil
        if self.missedKeys.count > 128 {
            self.missedKeys.removeAll()
        }
        self.missedKeys.insert(trackKey)
        completion(nil, nil)
    }

    private func downloadImage(
        from url: URL,
        trackKey: String,
        token: UUID,
        darkerColors: Bool,
        completion: @escaping (UIImage?, KyoMusicArtworkPalette?) -> Void
    ) {
        let task = self.session.dataTask(with: url) { [weak self] data, response, error in
            guard let self else { return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let image: UIImage? = (error == nil && status < 400) ? data.flatMap { $0.isEmpty ? nil : UIImage(data: $0) } : nil
            var palette: KyoMusicArtworkPalette?
            if let image {
                palette = KyoMusicArtworkPalette.extract(from: image, darkerSystemColors: darkerColors)
                let nsKey = trackKey as NSString
                self.imageCache.setObject(image, forKey: nsKey)
                if let palette {
                    self.paletteCache.setObject(palette, forKey: nsKey)
                }
                self.writeDiskImage(image, for: trackKey)
            }
            DispatchQueue.main.async {
                guard self.activeToken == token else { return }
                completion(image, palette)
            }
        }
        self.activeTask = task
        task.resume()
    }

    private static func normalizedTokens(_ text: String) -> Set<String> {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let parts = folded.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count >= 2 }
        return Set(parts)
    }

    private static func matchScore(candidateTitle: String, candidateArtist: String, targetTitle: String, targetArtist: String) -> Int {
        let titleTarget = self.normalizedTokens(targetTitle)
        let titleCand = self.normalizedTokens(candidateTitle)
        guard !titleTarget.isEmpty else { return 0 }
        let titleHits = titleTarget.intersection(titleCand).count
        if titleHits == 0 { return 0 }

        var score = titleHits * 10
        if !targetArtist.isEmpty {
            let artistTarget = self.normalizedTokens(targetArtist)
            let artistCand = self.normalizedTokens(candidateArtist)
            let artistHits = artistTarget.intersection(artistCand).count
            if !artistTarget.isEmpty && artistHits == 0 {
                return 0
            }
            score += artistHits * 12
        }
        return score
    }

    private func bestITunesArtworkURL(from results: [[String: Any]], targetTitle: String, targetArtist: String) -> URL? {
        var bestScore = 0
        var bestString: String?
        for item in results {
            guard let art = item["artworkUrl100"] as? String, !art.isEmpty else { continue }
            let track = item["trackName"] as? String ?? ""
            let artist = item["artistName"] as? String ?? ""
            let score = Self.matchScore(candidateTitle: track, candidateArtist: artist, targetTitle: targetTitle, targetArtist: targetArtist)
            if score > bestScore {
                bestScore = score
                bestString = art
            }
        }
        guard bestScore > 0, let raw = bestString else { return nil }
        let highRes = raw
            .replacingOccurrences(of: "100x100bb", with: "600x600bb")
            .replacingOccurrences(of: "100x100", with: "600x600")
        return URL(string: highRes) ?? URL(string: raw)
    }

    private func bestDeezerArtworkURL(from results: [[String: Any]], targetTitle: String, targetArtist: String) -> URL? {
        var bestScore = 0
        var bestString: String?
        for item in results {
            guard let album = item["album"] as? [String: Any] else { continue }
            let cover = (album["cover_xl"] as? String) ?? (album["cover_big"] as? String) ?? (album["cover_medium"] as? String)
            guard let cover, !cover.isEmpty else { continue }
            let track = item["title"] as? String ?? ""
            let artist = (item["artist"] as? [String: Any])?["name"] as? String ?? ""
            let score = Self.matchScore(candidateTitle: track, candidateArtist: artist, targetTitle: targetTitle, targetArtist: targetArtist)
            if score > bestScore {
                bestScore = score
                bestString = cover
            }
        }
        guard bestScore > 0, let raw = bestString else { return nil }
        return URL(string: raw)
    }

    // MARK: - Disk Cache

    private func diskURL(for key: String) -> URL? {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        let name = String(format: "%016llx.jpg", hash)
        return self.cacheDirectory?.appendingPathComponent(name)
    }

    private func readDiskImage(for key: String, completion: @escaping (UIImage?) -> Void) {
        guard let url = self.diskURL(for: key) else {
            completion(nil)
            return
        }
        self.diskQueue.async {
            if let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
               let modDate = values.contentModificationDate,
               Date().timeIntervalSince(modDate) > Self.diskTTL {
                try? FileManager.default.removeItem(at: url)
                completion(nil)
                return
            }
            guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
                completion(nil)
                return
            }
            completion(image)
        }
    }

    private func writeDiskImage(_ image: UIImage, for key: String) {
        guard let directory = self.cacheDirectory, let url = self.diskURL(for: key) else { return }
        self.diskQueue.async {
            guard let data = image.jpegData(compressionQuality: 0.88) else { return }
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try data.write(to: url, options: [.atomic])
                guard let files = try? FileManager.default.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: [.contentModificationDateKey],
                    options: [.skipsHiddenFiles]
                ), files.count > Self.maxDiskFiles else {
                    return
                }
                let sorted = files.sorted { a, b in
                    let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    return da < db
                }
                for stale in sorted.prefix(files.count - Self.maxDiskFiles) {
                    try? FileManager.default.removeItem(at: stale)
                }
            } catch {
                // Non-fatal cache write failure.
            }
        }
    }
}

// MARK: - Animated Color Flow Backdrop Layer

final class KyoMusicFlowLayer: CALayer {
    private struct DiscSpec {
        let x: CGFloat
        let y: CGFloat
        let diameter: CGFloat
        let driftX: CGFloat
        let driftY: CGFloat
        let loopDuration: CFTimeInterval
        let clockwise: Bool
        let breathDuration: CFTimeInterval
    }

    private static let specs: [DiscSpec] = [
        DiscSpec(x: 0.22, y: 0.20, diameter: 0.82, driftX: 0.26, driftY: 0.10, loopDuration: 29.0, clockwise: true, breathDuration: 13.0),
        DiscSpec(x: 0.80, y: 0.28, diameter: 0.76, driftX: 0.22, driftY: 0.12, loopDuration: 37.0, clockwise: false, breathDuration: 17.0),
        DiscSpec(x: 0.20, y: 0.74, diameter: 0.80, driftX: 0.24, driftY: 0.11, loopDuration: 31.0, clockwise: false, breathDuration: 19.0),
        DiscSpec(x: 0.78, y: 0.84, diameter: 0.82, driftX: 0.26, driftY: 0.09, loopDuration: 41.0, clockwise: true, breathDuration: 11.0),
        DiscSpec(x: 0.50, y: 0.50, diameter: 0.76, driftX: 0.18, driftY: 0.14, loopDuration: 53.0, clockwise: true, breathDuration: 23.0)
    ]

    private static let noActions: [String: CAAction] = {
        let off = NSNull()
        return [
            "bounds": off, "position": off, "frame": off, "transform": off,
            "backgroundColor": off, "colors": off, "hidden": off, "opacity": off
        ]
    }()

    private static let breathSmall: CGFloat = 0.85
    private static let breathLarge: CGFloat = 1.18
    private static let recolorDuration: CFTimeInterval = 1.15
    private static let baseShade: CGFloat = 0.64

    private let baseLayer = CALayer()
    private var discLayers: [CAGradientLayer] = []
    private let shadeLayer = CAGradientLayer()

    private var laidOutSize: CGSize = .zero
    private var elapsed: CFTimeInterval = 0.0
    private var movingSince: CFTimeInterval = 0.0
    private var _isMoving = false
    private(set) var currentBaseColor = UIColor(red: 0.06, green: 0.07, blue: 0.10, alpha: 1.0)

    var isMoving: Bool {
        get { self._isMoving }
        set {
            guard newValue != self._isMoving else { return }
            self._isMoving = newValue
            if newValue {
                self.startMotion()
            } else {
                self.stopMotion()
            }
        }
    }

    override init() {
        super.init()
        self.setupLayers()
    }

    override init(layer: Any) {
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.setupLayers()
    }

    private func setupLayers() {
        self.actions = Self.noActions
        self.masksToBounds = true

        self.baseLayer.actions = Self.noActions
        self.baseLayer.backgroundColor = self.currentBaseColor.cgColor
        self.addSublayer(self.baseLayer)

        for idx in 0..<Self.specs.count {
            let disc = CAGradientLayer()
            disc.actions = Self.noActions
            disc.type = .radial
            disc.startPoint = CGPoint(x: 0.5, y: 0.5)
            disc.endPoint = CGPoint(x: 1.0, y: 1.0)
            disc.locations = [0.0, 0.45, 1.0]
            disc.colors = Self.discColors(for: .clear)
            if idx == Self.specs.count - 1 {
                self.insertSublayer(disc, above: self.baseLayer)
            } else {
                self.addSublayer(disc)
            }
            self.discLayers.append(disc)
        }

        self.shadeLayer.actions = Self.noActions
        self.shadeLayer.colors = [
            UIColor.black.withAlphaComponent(0.14).cgColor,
            UIColor.black.withAlphaComponent(0.04).cgColor,
            UIColor.black.withAlphaComponent(0.30).cgColor
        ]
        self.shadeLayer.locations = [0.0, 0.42, 1.0]
        self.addSublayer(self.shadeLayer)

        self.setPalette(.defaultAmbient, animated: false)
    }

    override func layoutSublayers() {
        super.layoutSublayers()
        let bounds = self.bounds
        self.baseLayer.frame = bounds
        self.shadeLayer.frame = bounds
        guard bounds.size != self.laidOutSize, bounds.width >= 1.0, bounds.height >= 1.0 else { return }
        self.laidOutSize = bounds.size

        let wasMoving = self._isMoving
        if wasMoving {
            self.stopMotion()
        }
        let side = max(bounds.width, bounds.height)
        for (idx, disc) in self.discLayers.enumerated() {
            let diameter = (side * Self.specs[idx].diameter).rounded()
            disc.bounds = CGRect(x: 0.0, y: 0.0, width: diameter, height: diameter)
            disc.position = self.restPosition(for: idx)
            disc.transform = CATransform3DIdentity
        }
        if wasMoving {
            self.startMotion()
        }
    }

    func setPalette(_ palette: KyoMusicArtworkPalette, animated: Bool) {
        let colors = palette.flowColors
        guard colors.count >= self.discLayers.count else { return }
        let shadedBase = Self.shadedColor(colors[4], factor: Self.baseShade)
        self.currentBaseColor = shadedBase

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.recolor(self.baseLayer, key: "backgroundColor", to: shadedBase.cgColor, animated: animated)
        for (idx, disc) in self.discLayers.enumerated() {
            self.recolor(disc, key: "colors", to: Self.discColors(for: colors[idx]), animated: animated)
        }
        CATransaction.commit()
    }

    private func restPosition(for index: Int) -> CGPoint {
        let spec = Self.specs[index]
        return CGPoint(x: self.bounds.width * spec.x, y: self.bounds.height * spec.y)
    }

    private func makeLoopPath(for index: Int) -> CGPath {
        let spec = Self.specs[index]
        let rest = self.restPosition(for: index)
        let rx = self.bounds.width * spec.driftX
        let ry = self.bounds.height * spec.driftY
        let path = CGMutablePath()
        let endAngle: CGFloat = .pi + (spec.clockwise ? -2.0 : 2.0) * .pi
        path.addArc(center: .zero, radius: 1.0, startAngle: .pi, endAngle: endAngle, clockwise: spec.clockwise)
        var transform = CGAffineTransform(a: rx, b: 0.0, c: 0.0, d: ry, tx: rest.x + rx, ty: rest.y)
        return path.copy(using: &transform) ?? path
    }

    private func startMotion() {
        guard self.bounds.width >= 1.0 else { return }
        self.movingSince = CACurrentMediaTime()
        for (idx, disc) in self.discLayers.enumerated() {
            let spec = Self.specs[idx]
            let drift = CAKeyframeAnimation(keyPath: "position")
            drift.path = self.makeLoopPath(for: idx)
            drift.calculationMode = .paced
            drift.duration = spec.loopDuration
            drift.repeatCount = .greatestFiniteMagnitude
            drift.timeOffset = self.elapsed.truncatingRemainder(dividingBy: spec.loopDuration)
            if #available(iOS 15.0, *) {
                drift.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 60, preferred: 30)
            }
            disc.add(drift, forKey: "kyoFlowDrift")

            let breath = CABasicAnimation(keyPath: "transform.scale")
            breath.fromValue = Self.breathSmall
            breath.toValue = Self.breathLarge
            breath.duration = spec.breathDuration
            breath.autoreverses = true
            breath.repeatCount = .greatestFiniteMagnitude
            breath.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            breath.timeOffset = self.elapsed.truncatingRemainder(dividingBy: 2.0 * spec.breathDuration)
            if #available(iOS 15.0, *) {
                breath.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 60, preferred: 30)
            }
            disc.add(breath, forKey: "kyoFlowBreath")
        }
    }

    private func stopMotion() {
        if self.movingSince > 0.0 {
            self.elapsed += CACurrentMediaTime() - self.movingSince
        }
        self.movingSince = 0.0
        for disc in self.discLayers {
            if let shown = disc.presentation() {
                disc.position = shown.position
                disc.transform = shown.transform
            }
            disc.removeAnimation(forKey: "kyoFlowDrift")
            disc.removeAnimation(forKey: "kyoFlowBreath")
        }
    }

    private func recolor(_ layer: CALayer, key: String, to value: Any, animated: Bool) {
        let from = (layer.presentation() ?? layer).value(forKey: key)
        layer.setValue(value, forKey: key)
        guard animated, let from else { return }
        let blend = CABasicAnimation(keyPath: key)
        blend.fromValue = from
        blend.toValue = value
        blend.duration = Self.recolorDuration
        blend.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(blend, forKey: key)
    }

    private static func shadedColor(_ color: UIColor, factor: CGFloat) -> UIColor {
        var r: CGFloat = 0.0
        var g: CGFloat = 0.0
        var b: CGFloat = 0.0
        var a: CGFloat = 1.0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return color }
        return UIColor(red: r * factor, green: g * factor, blue: b * factor, alpha: 1.0)
    }

    private static func discColors(for color: UIColor) -> [CGColor] {
        return [
            color.cgColor,
            color.withAlphaComponent(0.55).cgColor,
            color.withAlphaComponent(0.0).cgColor
        ]
    }
}
