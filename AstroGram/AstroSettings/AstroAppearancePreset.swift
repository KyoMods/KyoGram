import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Version 1 is deliberately distinct from UserDefaults and Telegram themes.
public struct AstroAppearancePreset: Equatable {
    public enum Toggle: String, CaseIterable {
        case compactFolderTitles, compactChatRows, singleLinePreviews
        case bubbleGlow, hideDeleteParticles, sendLandingPulse
        case risingMessageText, typingWave, authorMiniAvatar

        fileprivate var layoutOption: AstroChatListOption? {
            switch self {
            case .compactFolderTitles: return .compactFolderTitles
            case .compactChatRows: return .compactRows
            case .singleLinePreviews: return .compactPreview
            default: return nil
            }
        }

        fileprivate var effect: AstroChatEffect? {
            switch self {
            case .bubbleGlow: return .bubbleGlow
            case .hideDeleteParticles: return .hideDeleteParticles
            case .sendLandingPulse: return .sendLandingPulse
            case .risingMessageText: return .risingMessageText
            case .typingWave: return .typingWave
            case .authorMiniAvatar: return .authorMiniAvatar
            default: return nil
            }
        }
    }

    public enum Failure: Error, Equatable {
        case size, format, file
    }

    public static let filename = "KyoGram-Appearance.txt"
    public static let maximumFileBytes = 2048
    private static let header = "KyoGram Appearance Preset 1"
    private static let legacyHeader = "AstroGram Appearance Preset 1"
    private static let glassKey = "inlineButtonGlass"

    private let enabled: Set<Toggle>
    public let inlineGlass: AstroInlineButtonGlass

    private init(enabled: Set<Toggle>, inlineGlass: AstroInlineButtonGlass) {
        self.enabled = enabled
        self.inlineGlass = inlineGlass
    }

    public func isEnabled(_ toggle: Toggle) -> Bool {
        return self.enabled.contains(toggle)
    }

    public static func capture(accountRecordId: Int64, defaults: UserDefaults = .standard) -> Self {
        let layout = AstroChatListPreferences(defaults: defaults)
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        let enabled = Toggle.allCases.filter { field in
            if let option = field.layoutOption {
                return layout[option]
            } else if let effect = field.effect {
                return effects.isEnabled(effect, accountId: accountRecordId)
            }
            return false
        }
        return Self(enabled: Set(enabled), inlineGlass: effects.inlineButtonGlass(accountId: accountRecordId))
    }

    /// The caller confirms the preview and rechecks the current account first.
    /// No account or peer identifiers are read from the document.
    public func apply(accountRecordId: Int64, defaults: UserDefaults = .standard) {
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        for field in Toggle.allCases {
            if let effect = field.effect {
                effects.setEnabled(effect, enabled: self.isEnabled(field), accountId: accountRecordId)
            }
        }
        effects.setInlineButtonGlass(self.inlineGlass, accountId: accountRecordId)
        AstroChatListPreferences(defaults: defaults).applyPortableAppearance(
            compactFolderTitles: self.isEnabled(.compactFolderTitles),
            compactRows: self.isEnabled(.compactChatRows),
            compactPreview: self.isEnabled(.singleLinePreviews)
        )
    }

    public func encode() -> Data {
        let values = Toggle.allCases.map { field in
            return "\(field.rawValue)=\(self.isEnabled(field) ? "true" : "false")"
        }
        let style: String
        switch self.inlineGlass {
        case .stock: style = "stock"
        case .system: style = "system"
        case .tinted: style = "tinted"
        }
        return Data(([Self.header] + values + ["\(Self.glassKey)=\(style)"]).joined(separator: "\n").appending("\n").utf8)
    }

    public static func decode(_ data: Data) throws -> Self {
        guard !data.isEmpty, data.count <= Self.maximumFileBytes else { throw Failure.size }
        guard let text = String(data: data, encoding: .utf8) else { throw Failure.format }
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        if lines.last == "" {
            lines.removeLast()
        }
        guard lines.count == Toggle.allCases.count + 2, (lines.first == Self.header || lines.first == Self.legacyHeader) else { throw Failure.format }
        var seen = Set<Toggle>()
        var enabled = Set<Toggle>()
        var glass: AstroInlineButtonGlass?
        for line in lines.dropFirst() {
            let pair = line.split(separator: "=", omittingEmptySubsequences: false)
            guard pair.count == 2 else { throw Failure.format }
            if pair[0] == Self.glassKey {
                // v1 is frozen to these three renderer modes.
                guard glass == nil, ["stock", "system", "tinted"].contains(String(pair[1])),
                      let style = AstroInlineButtonGlass(rawValue: String(pair[1])) else { throw Failure.format }
                glass = style
            } else {
                guard let field = Toggle(rawValue: String(pair[0])), seen.insert(field).inserted else { throw Failure.format }
                switch pair[1] {
                case "true": enabled.insert(field)
                case "false": break
                default: throw Failure.format
                }
            }
        }
        guard seen.count == Toggle.allCases.count, let glass else { throw Failure.format }
        return Self(enabled: enabled, inlineGlass: glass)
    }

    /// Called off the main queue after the user selects a file. Bounded by the
    /// descriptor's size and by the actual bytes read, never by its extension.
    public static func readFile(_ url: URL) throws -> Self {
        guard url.isFileURL, url.pathExtension.lowercased() == "txt" else { throw Failure.file }
        let fd = open(url.path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw Failure.file }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFREG) else {
            throw Failure.file
        }
        guard info.st_size > 0, info.st_size <= Self.maximumFileBytes else { throw Failure.size }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
        var data = Data()
        while data.count <= Self.maximumFileBytes {
            let remaining = Self.maximumFileBytes + 1 - data.count
            guard let chunk = try handle.read(upToCount: remaining), !chunk.isEmpty else { break }
            data.append(chunk)
        }
        return try Self.decode(data)
    }
}
