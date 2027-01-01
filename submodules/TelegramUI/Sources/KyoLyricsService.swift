import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// KYOGRAM: Multi-provider synced lyrics loader with memory + disk caching and per-track cancellation.

final class KyoLyricsService {
    static let shared = KyoLyricsService()

    private struct DiskEntry: Codable {
        var timestamp: TimeInterval
        var result: KyoLyricsResult?
        var instrumental: Bool
    }

    private enum CacheState {
        case found(KyoLyricsResult)
        case instrumental
        case notFound
    }

    private final class FetchOperation {
        let token = UUID()
        let trackKey: String
        let queries: [KyoLyricsQuery]
        var queryIndex = 0
        var providerIndex = 0
        var merged = KyoLyricsResult()
        var cancelled = false
        var activeTask: URLSessionDataTask?
        var networkFailed = false
        var completions: [(KyoLyricsStatus, KyoLyricsResult?) -> Void] = []

        init(trackKey: String, queries: [KyoLyricsQuery]) {
            self.trackKey = trackKey
            self.queries = queries
        }

        func cancel() {
            self.cancelled = true
            self.activeTask?.cancel()
            self.activeTask = nil
        }
    }

    private static let requestTimeout: TimeInterval = 6.0
    private static let maxMemoryEntries = 64
    private static let maxDiskEntries = 180
    private static let diskEntryTTL: TimeInterval = 14 * 24 * 60 * 60

    private static let biniEndpoint = "https://lyrics-api.binimum.org/"
    private static let mxmBaseURL = "https://apic-appmobile.musixmatch.com/ws/1.1/"
    private static let mxmAppID = "mac-ios-v2.0"
    private static let mxmTokenDefaultsKey = "KyoGram.lyrics.mxmToken"
    private static let unisonEndpoint = "https://unison.boidu.dev/lyrics"
    private static let neteaseBaseURL = "https://music.163.com/api/"
    private static let lrcLibGetEndpoint = "https://lrclib.net/api/get"
    private static let lrcLibSearchEndpoint = "https://lrclib.net/api/search"

    private let session: URLSession
    private let diskQueue = DispatchQueue(label: "app.kyogram.lyrics.disk", qos: .utility)
    private let cacheDirectory: URL?

    private var memoryCache: [String: CacheState] = [:]
    private var memoryOrder: [String] = []
    private var activeOperation: FetchOperation?

    private var mxmTokenWaiters: [(String?) -> Void] = []
    private var mxmTokenRefusedAt: Date?

    private init() {
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = Self.requestTimeout
        config.timeoutIntervalForResource = 12.0
        self.session = URLSession(configuration: config)
        if let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            self.cacheDirectory = caches.appendingPathComponent("KyoLyricsCache", isDirectory: true)
        } else {
            self.cacheDirectory = nil
        }
    }

    // MARK: - Public API (Main Thread)

    @discardableResult
    func fetch(
        query: KyoLyricsQuery,
        forceReload: Bool = false,
        completion: @escaping (KyoLyricsStatus, KyoLyricsResult?) -> Void
    ) -> UUID {
        let trackKey = query.trackKey
        guard !trackKey.isEmpty, !query.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(.notFound, nil)
            return UUID()
        }

        if forceReload {
            self.removeCached(for: trackKey)
        } else if let cached = self.memoryCache[trackKey] {
            switch cached {
            case let .found(result):
                completion(.found, result)
            case .instrumental:
                completion(.instrumental, nil)
            case .notFound:
                completion(.notFound, nil)
            }
            return UUID()
        }

        if let current = self.activeOperation, current.trackKey == trackKey, !current.cancelled, !forceReload {
            current.completions.append(completion)
            return current.token
        }

        // Cancel any previous track's in-flight network request immediately.
        self.activeOperation?.cancel()
        self.activeOperation = nil

        let candidates = KyoLyricsTitleNormalizer.candidateQueries(for: query)
        let operation = FetchOperation(trackKey: trackKey, queries: candidates)
        operation.completions.append(completion)
        self.activeOperation = operation

        if forceReload {
            self.step(operation)
            return operation.token
        }

        // Check disk cache asynchronously before hitting providers.
        self.readDiskCache(for: trackKey) { [weak self] diskEntry in
            DispatchQueue.main.async {
                guard let self, !operation.cancelled, self.activeOperation === operation else { return }
                if let diskEntry {
                    if let result = diskEntry.result, !result.lines.isEmpty {
                        self.storeMemory(.found(result), for: trackKey)
                        self.complete(operation, status: .found, result: result)
                        return
                    } else if diskEntry.instrumental {
                        self.storeMemory(.instrumental, for: trackKey)
                        self.complete(operation, status: .instrumental, result: nil)
                        return
                    }
                }
                self.step(operation)
            }
        }

        return operation.token
    }

    func cancelCurrentFetch() {
        self.activeOperation?.cancel()
        self.activeOperation = nil
    }

    func clearCache(for trackKey: String) {
        self.removeCached(for: trackKey)
    }

    // MARK: - Walk Orchestration

    private enum ProviderKind: Int, CaseIterable {
        case biniLyrics = 0
        case musixmatch = 1
        case unison = 2
        case netease = 3
        case lrcLib = 4

        var displayName: String {
            switch self {
            case .biniLyrics: return "Apple Music"
            case .musixmatch: return "Musixmatch"
            case .unison: return "Unison"
            case .netease: return "NetEase"
            case .lrcLib: return "LRCLIB"
            }
        }
    }

    private func step(_ operation: FetchOperation) {
        guard !operation.cancelled, self.activeOperation === operation else { return }

        // Stop immediately once we have synced lyrics (providers are ordered best-first: TTML/richsync -> YRC -> LRC).
        if operation.merged.synced && !operation.merged.lines.isEmpty {
            self.finish(operation)
            return
        }

        let providers = ProviderKind.allCases
        if operation.providerIndex >= providers.count {
            if operation.queryIndex + 1 < operation.queries.count && !operation.merged.instrumental {
                operation.queryIndex += 1
                operation.providerIndex = 0
                self.step(operation)
                return
            }
            self.finish(operation)
            return
        }

        let query = operation.queries[operation.queryIndex]
        let provider = providers[operation.providerIndex]
        operation.providerIndex += 1

        self.ask(provider: provider, query: query, operation: operation) { [weak self] fresh in
            guard let self, !operation.cancelled, self.activeOperation === operation else { return }
            if let fresh {
                if fresh.instrumental {
                    operation.merged.instrumental = true
                    self.finish(operation)
                    return
                }
                if self.isBetter(fresh: fresh, than: operation.merged) {
                    operation.merged = fresh
                    operation.merged.provider = provider.displayName
                }
            }
            self.step(operation)
        }
    }

    private func isBetter(fresh: KyoLyricsResult, than current: KyoLyricsResult) -> Bool {
        guard !fresh.lines.isEmpty else { return false }
        if current.lines.isEmpty { return true }
        return KyoLyricsTimingEngine.finestTiming(in: fresh.lines) < KyoLyricsTimingEngine.finestTiming(in: current.lines)
    }

    private func finish(_ operation: FetchOperation) {
        guard !operation.cancelled, self.activeOperation === operation else { return }
        let key = operation.trackKey
        let hasLines = !operation.merged.lines.isEmpty

        if hasLines {
            let result = operation.merged
            self.storeMemory(.found(result), for: key)
            self.writeDiskCache(DiskEntry(timestamp: Date().timeIntervalSince1970, result: result, instrumental: false), for: key)
            self.complete(operation, status: .found, result: result)
        } else if operation.merged.instrumental {
            self.storeMemory(.instrumental, for: key)
            self.writeDiskCache(DiskEntry(timestamp: Date().timeIntervalSince1970, result: nil, instrumental: true), for: key)
            self.complete(operation, status: .instrumental, result: nil)
        } else {
            if !operation.networkFailed {
                self.storeMemory(.notFound, for: key)
            }
            self.complete(operation, status: .notFound, result: nil)
        }
    }

    private func complete(_ operation: FetchOperation, status: KyoLyricsStatus, result: KyoLyricsResult?) {
        let callbacks = operation.completions
        operation.completions.removeAll()
        if self.activeOperation === operation {
            self.activeOperation = nil
        }
        for callback in callbacks {
            callback(status, result)
        }
    }

    // MARK: - HTTP Helpers

    private func buildURL(_ base: String, query: [String: String]) -> URL? {
        guard var components = URLComponents(string: base) else { return nil }
        components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        return components.url
    }

    private func sendRequest(
        _ request: URLRequest,
        operation: FetchOperation,
        completion: @escaping (Data?) -> Void
    ) {
        guard !operation.cancelled else { return }
        let task = self.session.dataTask(with: request) { data, response, error in
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            let failed = (error != nil && (error as? URLError)?.code != .cancelled) || statusCode == 429 || statusCode >= 500
            DispatchQueue.main.async {
                if operation.cancelled { return }
                if failed {
                    operation.networkFailed = true
                }
                if error != nil || statusCode >= 400 {
                    completion(nil)
                } else {
                    completion(data)
                }
            }
        }
        operation.activeTask = task
        task.resume()
    }

    private func getJSON(
        url: URL?,
        headers: [String: String] = [:],
        timeout: TimeInterval = KyoLyricsService.requestTimeout,
        operation: FetchOperation,
        completion: @escaping (Any?) -> Void
    ) {
        guard let url else {
            completion(nil)
            return
        }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        for (key, value) in headers {
            req.setValue(value, forHTTPHeaderField: key)
        }
        self.sendRequest(req, operation: operation) { data in
            guard let data, !data.isEmpty else {
                completion(nil)
                return
            }
            let json = try? JSONSerialization.jsonObject(with: data, options: [])
            completion(json)
        }
    }

    private func getText(
        url: URL?,
        operation: FetchOperation,
        completion: @escaping (String?) -> Void
    ) {
        guard let url else {
            completion(nil)
            return
        }
        let req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: Self.requestTimeout)
        self.sendRequest(req, operation: operation) { data in
            guard let data, !data.isEmpty else {
                completion(nil)
                return
            }
            completion(String(data: data, encoding: .utf8))
        }
    }

    // MARK: - Providers

    private func ask(
        provider: ProviderKind,
        query: KyoLyricsQuery,
        operation: FetchOperation,
        completion: @escaping (KyoLyricsResult?) -> Void
    ) {
        switch provider {
        case .biniLyrics:
            self.askBiniLyrics(query: query, operation: operation, completion: completion)
        case .musixmatch:
            self.askMusixmatch(query: query, operation: operation, completion: completion)
        case .unison:
            self.askUnison(query: query, operation: operation, completion: completion)
        case .netease:
            self.askNetEase(query: query, operation: operation, completion: completion)
        case .lrcLib:
            self.askLrcLib(query: query, operation: operation, completion: completion)
        }
    }

    // 1. BiniLyrics (TTML word/syllable & line timing)
    private func askBiniLyrics(
        query: KyoLyricsQuery,
        operation: FetchOperation,
        completion: @escaping (KyoLyricsResult?) -> Void
    ) {
        guard !query.title.isEmpty, !query.artist.isEmpty else {
            completion(nil)
            return
        }
        var params = ["track": query.title, "artist": query.artist]
        if query.durationSeconds > 0 {
            params["duration"] = String(query.durationSeconds)
        }
        if let album = query.album, !album.isEmpty {
            params["album"] = album
        }
        self.getJSON(url: self.buildURL(Self.biniEndpoint, query: params), operation: operation) { [weak self] root in
            guard let self,
                  let dict = root as? [String: Any],
                  let results = dict["results"] as? [[String: Any]] else {
                completion(nil)
                return
            }
            var best: [String: Any]?
            var bestWordTimed = false
            var bestOff = Int.max
            for item in results {
                guard item["lyricsUrl"] is String else { continue }
                let length = (item["duration"] as? NSNumber)?.intValue ?? 0
                let off = (query.durationSeconds > 0 && length > 0) ? abs(length - query.durationSeconds) : 0
                if off > 4 { continue }
                let wordTimed = (item["timing_type"] as? String) == "word"
                if best != nil && !(wordTimed && !bestWordTimed) && (bestWordTimed != wordTimed || off >= bestOff) {
                    continue
                }
                best = item
                bestWordTimed = wordTimed
                bestOff = off
            }
            guard let found = best,
                  let urlString = found["lyricsUrl"] as? String,
                  let ttmlURL = URL(string: urlString) else {
                completion(nil)
                return
            }
            self.getText(url: ttmlURL, operation: operation) { ttml in
                guard let ttml, let lines = KyoTTMLParser.parseLines(ttml) else {
                    completion(nil)
                    return
                }
                let wordTimed = bestWordTimed || KyoLyricsTimingEngine.finestTiming(in: lines) == .words
                completion(KyoLyricsResult(
                    synced: true,
                    wordTimed: wordTimed,
                    lines: lines
                ))
            }
        }
    }

    // 2. Musixmatch (richsync word -> subtitles line -> plain)
    private func mxmDig(_ value: Any?, _ path: String) -> Any? {
        var current = value
        for component in path.components(separatedBy: "/") {
            guard let dict = current as? [String: Any] else { return nil }
            current = dict[component]
        }
        return current
    }

    private func mxmBool(_ value: Any?) -> Bool {
        if let number = value as? NSNumber { return number.boolValue }
        if let flag = value as? Bool { return flag }
        return false
    }

    private func mxmParseJSON(_ value: Any?) -> Any? {
        if let text = value as? String, let data = text.data(using: .utf8) {
            return try? JSONSerialization.jsonObject(with: data, options: [])
        }
        if let data = value as? Data {
            return try? JSONSerialization.jsonObject(with: data, options: [])
        }
        return value
    }

    private func mxmCall(
        method: String,
        params: [String: String],
        operation: FetchOperation?,
        completion: @escaping ([String: Any]?) -> Void
    ) {
        var query = params
        query["format"] = "json"
        query["app_id"] = Self.mxmAppID
        guard let url = self.buildURL(Self.mxmBaseURL + method, query: query) else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 5.0)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("10.1.1", forHTTPHeaderField: "x-mxm-app-version")
        request.setValue("Musixmatch/2025120901 CFNetwork/3860.300.31 Darwin/25.2.0", forHTTPHeaderField: "X-User-Agent")

        let handleData: (Data?) -> Void = { [weak self] data in
            guard let self, let data, !data.isEmpty,
                  let root = try? JSONSerialization.jsonObject(with: data, options: []),
                  let message = self.mxmDig(root, "message") as? [String: Any] else {
                completion(nil)
                return
            }
            completion(message)
        }

        if let operation {
            self.sendRequest(request, operation: operation, completion: handleData)
        } else {
            self.session.dataTask(with: request) { data, response, error in
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                DispatchQueue.main.async {
                    handleData((error == nil && status < 400) ? data : nil)
                }
            }.resume()
        }
    }

    private func mxmWithToken(_ completion: @escaping (String?) -> Void) {
        if let stored = UserDefaults.standard.string(forKey: Self.mxmTokenDefaultsKey), !stored.isEmpty {
            completion(stored)
            return
        }
        if let refusedAt = self.mxmTokenRefusedAt, Date().timeIntervalSince(refusedAt) < 600.0 {
            completion(nil)
            return
        }
        self.mxmTokenWaiters.append(completion)
        if self.mxmTokenWaiters.count > 1 { return }

        self.mxmCall(method: "token.get", params: [:], operation: nil) { [weak self] message in
            guard let self else { return }
            let fresh = self.mxmDig(message, "body/user_token") as? String
            let usable = (fresh?.isEmpty == false) && fresh != "UpgradeRequired"
            if usable, let fresh {
                UserDefaults.standard.set(fresh, forKey: Self.mxmTokenDefaultsKey)
            } else {
                self.mxmTokenRefusedAt = Date()
            }
            let waiters = self.mxmTokenWaiters
            self.mxmTokenWaiters.removeAll()
            for waiter in waiters {
                waiter(usable ? fresh : nil)
            }
        }
    }

    private func mxmExtractResult(from calls: [String: Any]) -> KyoLyricsResult? {
        if self.mxmBool(self.mxmDig(calls, "matcher.track.get/message/body/track/instrumental")) {
            return KyoLyricsResult(instrumental: true)
        }
        if let richsync = self.mxmDig(calls, "track.richsync.get/message/body/richsync") as? [String: Any],
           !self.mxmBool(richsync["restricted"]),
           let body = self.mxmParseJSON(richsync["richsync_body"]) as? [[String: Any]],
           let lines = KyoRichsyncParser.parseLines(from: body) {
            return KyoLyricsResult(synced: true, wordTimed: true, lines: lines)
        }
        if let list = self.mxmDig(calls, "track.subtitles.get/message/body/subtitle_list") as? [[String: Any]],
           let subtitle = list.first?["subtitle"] as? [String: Any],
           !self.mxmBool(subtitle["restricted"]),
           let body = self.mxmParseJSON(subtitle["subtitle_body"]) as? [[String: Any]],
           !body.isEmpty {
            var starts: [Int] = []
            var texts: [String] = []
            for idx in body.indices {
                let rawText = body[idx]["text"] as? String ?? ""
                let isLast = idx + 1 == body.count
                let totalSec = (self.mxmDig(body[idx], "time/total") as? NSNumber)?.doubleValue ?? 0.0
                starts.append(Int((totalSec * 1000.0).rounded()))
                texts.append(isLast ? "" : (rawText.isEmpty ? "♪" : rawText))
            }
            if let lines = KyoLyricsTimingEngine.estimatedLines(starts: starts, texts: texts) {
                return KyoLyricsResult(synced: true, wordTimed: false, lines: lines)
            }
        }
        if let plain = self.mxmDig(calls, "track.lyrics.get/message/body/lyrics") as? [String: Any],
           !self.mxmBool(plain["restricted"]),
           let body = plain["lyrics_body"] as? String, !body.isEmpty {
            let texts = body.components(separatedBy: "\n").map { $0.isEmpty ? "♪" : $0 }
            if let lines = KyoLyricsTimingEngine.staticLines(texts: texts) {
                return KyoLyricsResult(synced: false, wordTimed: false, lines: lines)
            }
        }
        return nil
    }

    private func mxmQuery(
        _ query: KyoLyricsQuery,
        useDuration: Bool,
        renewToken: Bool,
        operation: FetchOperation,
        completion: @escaping (KyoLyricsResult?) -> Void
    ) {
        self.mxmWithToken { [weak self] token in
            guard let self, !operation.cancelled else { return }
            guard let token else {
                completion(nil)
                return
            }
            var params: [String: String] = [
                "usertoken": token,
                "q_track": query.title,
                "q_artist": query.artist,
                "namespace": "lyrics_richsynched",
                "subtitle_format": "mxm",
                "optional_calls": "track.richsync",
                "richsync_compact_type": "words"
            ]
            if useDuration && query.durationSeconds > 0 {
                params["q_duration"] = String(query.durationSeconds)
            }
            if let album = query.album, !album.isEmpty {
                params["q_album"] = album
            }
            self.mxmCall(method: "macro.subtitles.get", params: params, operation: operation) { [weak self] message in
                guard let self, !operation.cancelled else { return }
                let status = (self.mxmDig(message, "header/status_code") as? NSNumber)?.intValue ?? 0
                if status == 401 && renewToken {
                    UserDefaults.standard.removeObject(forKey: Self.mxmTokenDefaultsKey)
                    self.mxmQuery(query, useDuration: useDuration, renewToken: false, operation: operation, completion: completion)
                    return
                }
                guard status == 200, let calls = self.mxmDig(message, "body/macro_calls") as? [String: Any] else {
                    if useDuration {
                        self.mxmQuery(query, useDuration: false, renewToken: renewToken, operation: operation, completion: completion)
                    } else {
                        completion(nil)
                    }
                    return
                }
                let track = self.mxmDig(calls, "matcher.track.get/message/body/track") as? [String: Any]
                let matchSeconds = (track?["track_length"] as? NSNumber)?.intValue ?? 0
                let badDuration = query.durationSeconds > 0 && matchSeconds > 0 && abs(matchSeconds - query.durationSeconds) > 8
                var result = badDuration ? nil : self.mxmExtractResult(from: calls)
                if result == nil && track == nil && useDuration {
                    self.mxmQuery(query, useDuration: false, renewToken: renewToken, operation: operation, completion: completion)
                    return
                }
                if let track, !badDuration {
                    if result == nil && self.mxmBool(track["instrumental"]) {
                        result = KyoLyricsResult(instrumental: true)
                    }
                    if var res = result {
                        res.title = track["track_name"] as? String
                        res.artist = track["artist_name"] as? String
                        res.album = track["album_name"] as? String
                        res.durationSeconds = matchSeconds
                        result = res
                    }
                }
                completion(result)
            }
        }
    }

    private func askMusixmatch(
        query: KyoLyricsQuery,
        operation: FetchOperation,
        completion: @escaping (KyoLyricsResult?) -> Void
    ) {
        guard !query.title.isEmpty, !query.artist.isEmpty else {
            completion(nil)
            return
        }
        self.mxmQuery(query, useDuration: query.durationSeconds > 0, renewToken: true, operation: operation, completion: completion)
    }

    // 3. Unison (TTML)
    private func askUnison(
        query: KyoLyricsQuery,
        operation: FetchOperation,
        completion: @escaping (KyoLyricsResult?) -> Void
    ) {
        guard !query.title.isEmpty, !query.artist.isEmpty else {
            completion(nil)
            return
        }
        var params = ["song": query.title, "artist": query.artist]
        if query.durationSeconds > 0 {
            params["duration"] = String(query.durationSeconds)
        }
        if let album = query.album, !album.isEmpty {
            params["album"] = album
        }
        self.getJSON(url: self.buildURL(Self.unisonEndpoint, query: params), operation: operation) { root in
            guard let dict = root as? [String: Any],
                  let data = dict["data"] as? [String: Any],
                  (data["format"] as? String) == "ttml",
                  let ttml = data["lyrics"] as? String else {
                completion(nil)
                return
            }
            let length = (data["duration"] as? NSNumber)?.intValue ?? 0
            if query.durationSeconds > 0 && length > 0 && abs(length - query.durationSeconds) > 4 {
                completion(nil)
                return
            }
            guard let lines = KyoTTMLParser.parseLines(ttml) else {
                completion(nil)
                return
            }
            let wordTimed = (data["syncType"] as? String) == "richsync"
                || KyoLyricsTimingEngine.finestTiming(in: lines) == .words
            completion(KyoLyricsResult(synced: true, wordTimed: wordTimed, lines: lines))
        }
    }

    // 4. NetEase (YRC word timing)
    private func neteaseTrySongs(
        _ songIds: [Int64],
        index: Int,
        operation: FetchOperation,
        completion: @escaping ([KyoLyricsLine]?) -> Void
    ) {
        guard index < songIds.count, !operation.cancelled else {
            completion(nil)
            return
        }
        let url = self.buildURL(Self.neteaseBaseURL + "song/lyric/v1", query: [
            "id": String(songIds[index]),
            "lv": "1",
            "yv": "1",
            "tv": "-1"
        ])
        self.getJSON(
            url: url,
            headers: ["Referer": "https://music.163.com"],
            timeout: 3.0,
            operation: operation
        ) { [weak self] root in
            guard let self, !operation.cancelled else { return }
            if let dict = root as? [String: Any],
               let yrcObj = dict["yrc"] as? [String: Any],
               let yrc = yrcObj["lyric"] as? String,
               let lines = KyoYRCParser.parseLines(yrc) {
                completion(lines)
            } else {
                self.neteaseTrySongs(songIds, index: index + 1, operation: operation, completion: completion)
            }
        }
    }

    private func askNetEase(
        query: KyoLyricsQuery,
        operation: FetchOperation,
        completion: @escaping (KyoLyricsResult?) -> Void
    ) {
        let lead = KyoLyricsTitleNormalizer.leadArtist(query.artist).lowercased()
        guard !query.title.isEmpty, !lead.isEmpty, query.durationSeconds > 0 else {
            completion(nil)
            return
        }
        let url = self.buildURL(Self.neteaseBaseURL + "search/get", query: [
            "s": "\(query.title) \(lead)",
            "type": "1",
            "limit": "10"
        ])
        self.getJSON(
            url: url,
            headers: ["Referer": "https://music.163.com"],
            timeout: 3.0,
            operation: operation
        ) { [weak self] root in
            guard let self, !operation.cancelled else { return }
            guard let dict = root as? [String: Any],
                  let result = dict["result"] as? [String: Any],
                  let songs = result["songs"] as? [[String: Any]] else {
                completion(nil)
                return
            }
            var fitting: [(id: Int64, off: Int)] = []
            for song in songs {
                guard let id = (song["id"] as? NSNumber)?.int64Value else { continue }
                let durSec = ((song["duration"] as? NSNumber)?.intValue ?? 0) / 1000
                let off = abs(durSec - query.durationSeconds)
                if off > 3 { continue }
                guard let artists = song["artists"] as? [[String: Any]] else { continue }
                let matched = artists.contains { artist in
                    guard let name = (artist["name"] as? String)?.lowercased(), !name.isEmpty else { return false }
                    return name.contains(lead) || lead.contains(name)
                }
                if matched {
                    fitting.append((id: id, off: off))
                }
            }
            fitting.sort { $0.off < $1.off }
            let ids = Array(fitting.prefix(3).map(\.id))
            self.neteaseTrySongs(ids, index: 0, operation: operation) { lines in
                guard let lines, !lines.isEmpty else {
                    completion(nil)
                    return
                }
                completion(KyoLyricsResult(synced: true, wordTimed: true, lines: lines))
            }
        }
    }

    // 5. LRCLIB (Enhanced LRC / synced LRC / plain fallback)
    private func lrcLibResult(from record: [String: Any]) -> KyoLyricsResult? {
        if (record["instrumental"] as? Bool) == true || (record["instrumental"] as? NSNumber)?.boolValue == true {
            return KyoLyricsResult(instrumental: true)
        }
        if let synced = record["syncedLyrics"] as? String, !synced.isEmpty,
           let lines = KyoLRCParser.parseLines(synced) {
            let isWordTimed = KyoLyricsTimingEngine.finestTiming(in: lines) == .words
            return KyoLyricsResult(synced: true, wordTimed: isWordTimed, lines: lines)
        }
        if let plain = record["plainLyrics"] as? String, !plain.isEmpty {
            let texts = plain.components(separatedBy: .newlines).map { $0.isEmpty ? "♪" : $0 }
            if let lines = KyoLyricsTimingEngine.staticLines(texts: texts) {
                return KyoLyricsResult(synced: false, wordTimed: false, lines: lines)
            }
        }
        return nil
    }

    private func askLrcLib(
        query: KyoLyricsQuery,
        operation: FetchOperation,
        completion: @escaping (KyoLyricsResult?) -> Void
    ) {
        guard !query.title.isEmpty else {
            completion(nil)
            return
        }
        let headers = ["User-Agent": "KyoGram/1.0"]
        var searchParams = ["track_name": query.title]
        if !query.artist.isEmpty {
            searchParams["artist_name"] = query.artist
        }
        if let album = query.album, !album.isEmpty {
            searchParams["album_name"] = album
        }

        let fallbackSearch: () -> Void = { [weak self] in
            guard let self else { return }
            self.getJSON(url: self.buildURL(Self.lrcLibSearchEndpoint, query: searchParams), headers: headers, operation: operation) { [weak self] found in
                guard let self, let list = found as? [[String: Any]] else {
                    completion(nil)
                    return
                }
                var best: [String: Any]?
                for record in list {
                    let length = (record["duration"] as? NSNumber)?.intValue ?? 0
                    if query.durationSeconds > 0 && length > 0 && abs(length - query.durationSeconds) > 4 {
                        continue
                    }
                    if self.isBetterLrcRecord(record, than: best, targetSeconds: query.durationSeconds) {
                        best = record
                    }
                }
                completion(best.flatMap { self.lrcLibResult(from: $0) })
            }
        }

        guard query.durationSeconds > 0, !query.artist.isEmpty else {
            fallbackSearch()
            return
        }
        var exactParams = searchParams
        exactParams["duration"] = String(query.durationSeconds)
        self.getJSON(url: self.buildURL(Self.lrcLibGetEndpoint, query: exactParams), headers: headers, operation: operation) { [weak self] root in
            guard let self else { return }
            if let record = root as? [String: Any], let res = self.lrcLibResult(from: record) {
                completion(res)
            } else {
                fallbackSearch()
            }
        }
    }

    private func isBetterLrcRecord(_ record: [String: Any], than best: [String: Any]?, targetSeconds: Int) -> Bool {
        guard let best else { return true }
        let synced = (record["syncedLyrics"] as? String)?.isEmpty == false
        let wasSynced = (best["syncedLyrics"] as? String)?.isEmpty == false
        if synced != wasSynced { return synced }
        if targetSeconds > 0 {
            let len = (record["duration"] as? NSNumber)?.intValue ?? 0
            let prevLen = (best["duration"] as? NSNumber)?.intValue ?? 0
            if len > 0 && prevLen > 0 {
                return abs(len - targetSeconds) < abs(prevLen - targetSeconds)
            }
            if (len > 0) != (prevLen > 0) {
                return len > 0
            }
        }
        let lenA = (record["syncedLyrics"] as? String)?.count ?? (record["plainLyrics"] as? String)?.count ?? 0
        let lenB = (best["syncedLyrics"] as? String)?.count ?? (best["plainLyrics"] as? String)?.count ?? 0
        return lenA > lenB
    }

    // MARK: - Memory & Disk Cache

    private func storeMemory(_ state: CacheState, for key: String) {
        if self.memoryCache[key] == nil {
            self.memoryOrder.append(key)
        }
        self.memoryCache[key] = state
        while self.memoryOrder.count > Self.maxMemoryEntries {
            let evicted = self.memoryOrder.removeFirst()
            self.memoryCache.removeValue(forKey: evicted)
        }
    }

    private func removeCached(for key: String) {
        self.memoryCache.removeValue(forKey: key)
        self.memoryOrder.removeAll { $0 == key }
        guard let url = self.diskURL(for: key) else { return }
        self.diskQueue.async {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func stableFileName(for key: String) -> String {
        // FNV-1a 64-bit hash — deterministic across app launches.
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(format: "%016llx.json", hash)
    }

    private func diskURL(for key: String) -> URL? {
        return self.cacheDirectory?.appendingPathComponent(self.stableFileName(for: key))
    }

    private func readDiskCache(for key: String, completion: @escaping (DiskEntry?) -> Void) {
        guard let url = self.diskURL(for: key) else {
            completion(nil)
            return
        }
        self.diskQueue.async {
            guard let data = try? Data(contentsOf: url),
                  let entry = try? JSONDecoder().decode(DiskEntry.self, from: data) else {
                completion(nil)
                return
            }
            if Date().timeIntervalSince1970 - entry.timestamp > Self.diskEntryTTL {
                try? FileManager.default.removeItem(at: url)
                completion(nil)
                return
            }
            completion(entry)
        }
    }

    private func writeDiskCache(_ entry: DiskEntry, for key: String) {
        guard let directory = self.cacheDirectory, let url = self.diskURL(for: key) else { return }
        self.diskQueue.async {
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let data = try JSONEncoder().encode(entry)
                try data.write(to: url, options: [.atomic])
                self.pruneDiskCacheIfNeeded(in: directory)
            } catch {
                // Non-fatal cache write failure.
            }
        }
    }

    private func pruneDiskCacheIfNeeded(in directory: URL) {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ), files.count > Self.maxDiskEntries else {
            return
        }
        let sorted = files.sorted { lhs, rhs in
            let dateA = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let dateB = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return dateA < dateB
        }
        for file in sorted.prefix(files.count - Self.maxDiskEntries) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
