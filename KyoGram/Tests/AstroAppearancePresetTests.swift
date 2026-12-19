import AstroSettings
import Foundation
import XCTest

final class AstroAppearancePresetTests: XCTestCase {
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suite = "AstroAppearancePresetTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    private func fixture() throws -> String {
        var result = ""
        try self.withDefaults { defaults in
            result = String(decoding: AstroAppearancePreset.capture(accountRecordId: 12, defaults: defaults).encode(), as: UTF8.self)
        }
        return result
    }

    func testRoundTripUsesExplicitAllowlistAndAppliesOnlyScopedPreferences() throws {
        try self.withDefaults { defaults in
            let layout = AstroChatListPreferences(defaults: defaults)
            let effects = AstroChatEffectsPreferences(defaults: defaults)
            let unrelated = AstroSettings(defaults: defaults)
            let privacy = AstroPrivacySettings(accountId: 998_877, defaults: defaults)
            let source: Int64 = 123_456_789
            let target: Int64 = 987_654_321

            layout[.compactFolderTitles] = true
            layout[.compactRows] = true
            layout[.compactPreview] = false
            layout[.confirmOpeningStory] = true
            layout[.rememberFolder] = true
            layout.rememberSelection(91, accountId: target)
            unrelated.backgroundNotifications = true
            unrelated.translationProvider = .telegram
            privacy.ghostMode = true
            effects.setEnabled(.typingWave, enabled: true, accountId: source)
            effects.setEnabled(.authorMiniAvatar, enabled: true, accountId: source)
            effects.setEnabled(.bubbleGlow, enabled: true, accountId: target)
            effects.setInlineButtonGlass(.tinted, accountId: source)
            effects.setInlineButtonGlass(.system, accountId: target)

            let original = AstroAppearancePreset.capture(accountRecordId: source, defaults: defaults)
            let data = original.encode()
            let text = String(decoding: data, as: UTF8.self)
            let expectedKeys: Set<String> = [
                "compactFolderTitles", "compactChatRows", "singleLinePreviews", "bubbleGlow",
                "hideDeleteParticles", "sendLandingPulse", "risingMessageText", "typingWave", "authorMiniAvatar",
                "inlineButtonGlass"
            ]
            XCTAssertEqual(Set(text.split(separator: "\n").dropFirst().compactMap({ $0.split(separator: "=").first.map(String.init) })), expectedKeys)
            for excluded in [String(source), String(target), "ghost", "FolderId", "translation", "telegram", "notification"] {
                XCTAssertFalse(text.contains(excluded))
            }
            let decoded = try AstroAppearancePreset.decode(data)
            XCTAssertEqual(decoded, original)
            XCTAssertEqual(decoded.encode(), data)
            XCTAssertTrue(text.hasPrefix("KyoGram Appearance Preset 1\n"))
            let legacy = text.replacingOccurrences(of: "KyoGram Appearance Preset 1", with: "AstroGram Appearance Preset 1")
            XCTAssertEqual(try AstroAppearancePreset.decode(Data(legacy.utf8)), original)

            layout[.compactFolderTitles] = false
            layout[.compactRows] = false
            layout[.compactPreview] = true
            XCTAssertTrue(effects.isEnabled(.bubbleGlow, accountId: target))
            decoded.apply(accountRecordId: target, defaults: defaults)
            XCTAssertTrue(layout[.compactFolderTitles])
            XCTAssertTrue(layout[.compactRows])
            XCTAssertFalse(layout[.compactPreview])
            XCTAssertTrue(layout[.confirmOpeningStory])
            XCTAssertEqual(layout.rememberedSelection(accountId: target), 91)
            XCTAssertTrue(unrelated.backgroundNotifications)
            XCTAssertEqual(unrelated.translationProvider, .telegram)
            XCTAssertTrue(privacy.ghostMode)
            XCTAssertFalse(effects.isEnabled(.bubbleGlow, accountId: target))
            XCTAssertTrue(effects.isEnabled(.typingWave, accountId: target))
            XCTAssertTrue(effects.isEnabled(.authorMiniAvatar, accountId: target))
            XCTAssertEqual(effects.inlineButtonGlass(accountId: target), .tinted)
            XCTAssertEqual(AstroAppearancePreset.capture(accountRecordId: source, defaults: defaults), original)
        }
    }

    func testRejectsForeignVersionsUnknownDuplicateMissingAndInvalidValues() throws {
        let fixture = try self.fixture()
        let malformed = [
            fixture.replacingOccurrences(of: "Preset 1", with: "Preset 2"),
            fixture.replacingOccurrences(of: "inlineButtonGlass=stock", with: "inlineButtonGlass=https://example.invalid"),
            fixture.replacingOccurrences(of: "typingWave=false", with: "authorMiniAvatar=true"),
            fixture.replacingOccurrences(of: "typingWave=false", with: "accountId=123"),
            fixture.replacingOccurrences(of: "typingWave=false\n", with: ""),
            fixture.replacingOccurrences(of: "typingWave=false", with: "typingWave=0"),
            fixture.replacingOccurrences(of: "typingWave=false", with: "typingWave=false=extra"),
            fixture.replacingOccurrences(of: "typingWave=false", with: "typingWave=false\u{0000}"),
            fixture + "inlineButtonGlass=stock\n",
            "{}"
        ]
        for value in malformed {
            XCTAssertThrowsError(try AstroAppearancePreset.decode(Data(value.utf8))) { error in
                XCTAssertEqual(error as? AstroAppearancePreset.Failure, .format)
            }
        }
        XCTAssertThrowsError(try AstroAppearancePreset.decode(Data(repeating: 0x41, count: AstroAppearancePreset.maximumFileBytes + 1))) { error in
            XCTAssertEqual(error as? AstroAppearancePreset.Failure, .size)
        }
        XCTAssertThrowsError(try AstroAppearancePreset.decode(Data([0xff]))) { error in
            XCTAssertEqual(error as? AstroAppearancePreset.Failure, .format)
        }
    }

    func testDecodingDoesNotApplyAndPreviewCanHoldAStableSnapshot() throws {
        try self.withDefaults { defaults in
            let effects = AstroChatEffectsPreferences(defaults: defaults)
            let changed = try self.fixture().replacingOccurrences(of: "typingWave=false", with: "typingWave=true")
            let preview = try AstroAppearancePreset.decode(Data(changed.utf8))
            XCTAssertFalse(effects.isEnabled(.typingWave, accountId: 12))
            XCTAssertTrue(preview.isEnabled(.typingWave))
            XCTAssertFalse(AstroAppearancePreset.capture(accountRecordId: 12, defaults: defaults).isEnabled(.typingWave))
        }
    }

    func testAcceptsTextFileLineEndingsAndSupportedGlassModes() throws {
        let fixture = try self.fixture()
        for style in ["stock", "system", "tinted"] {
            let alternate = fixture.replacingOccurrences(of: "inlineButtonGlass=stock", with: "inlineButtonGlass=\(style)")
                .replacingOccurrences(of: "\n", with: "\r\n")
            XCTAssertEqual(try AstroAppearancePreset.decode(Data(alternate.utf8)).inlineGlass.rawValue, style)
        }
    }

    func testFileReaderRejectsOversizeSymlinksDirectoriesAndOtherTypes() throws {
        let fm = FileManager.default
        let directory = fm.temporaryDirectory.appendingPathComponent("AstroAppearanceTest-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: directory) }

        let data = Data(try self.fixture().utf8)
        let regular = directory.appendingPathComponent(AstroAppearancePreset.filename)
        try data.write(to: regular)
        XCTAssertEqual(try AstroAppearancePreset.readFile(regular), try AstroAppearancePreset.decode(data))
        let oversized = directory.appendingPathComponent("oversize.txt")
        try Data(repeating: 0x41, count: AstroAppearancePreset.maximumFileBytes + 1).write(to: oversized)
        XCTAssertThrowsError(try AstroAppearancePreset.readFile(oversized))
        let link = directory.appendingPathComponent("link.txt")
        try fm.createSymbolicLink(at: link, withDestinationURL: regular)
        XCTAssertThrowsError(try AstroAppearancePreset.readFile(link))
        let folder = directory.appendingPathComponent("directory.txt", isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        XCTAssertThrowsError(try AstroAppearancePreset.readFile(folder))
        let otherType = directory.appendingPathComponent("theme.json")
        try data.write(to: otherType)
        XCTAssertThrowsError(try AstroAppearancePreset.readFile(otherType))
    }
}
