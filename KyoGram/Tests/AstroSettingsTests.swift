import AstroSettings
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Darwin
import XCTest

final class AstroSettingsTests: XCTestCase {
    func testAstroAppearanceIsOptInRestorableAndExportable() throws {
        let suite = "AstroAppearance.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroAppearancePreferences(defaults: defaults)
        XCTAssertEqual(preferences.options, AstroAppearanceOptions())
        XCTAssertNil(preferences.options.preset.palette(dark: false))
        XCTAssertNil(preferences.options.bubbleShape.corners(preset: .native))

        let selected = AstroAppearanceOptions(preset: .meadow, accent: .violet, bubbleShape: .compact, senderColors: .neutral)
        preferences.setOptions(selected)
        XCTAssertEqual(AstroAppearancePreferences(defaults: defaults).options, selected)
        XCTAssertEqual(selected.resolved(increaseContrast: false), selected)
        XCTAssertEqual(selected.resolved(increaseContrast: true), AstroAppearanceOptions())
        XCTAssertEqual(preferences.options, selected)

        let data = try JSONEncoder().encode(selected)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(Set(object.keys), ["preset", "accent", "bubbleShape", "senderColors"])
        XCTAssertEqual(try JSONDecoder().decode(AstroAppearanceOptions.self, from: data), selected)
        XCTAssertEqual(selected.bubbleShape.corners(preset: .meadow)?.main, 8)
        XCTAssertEqual(AstroAppearanceBubbleShape.preset.corners(preset: .meadow)?.main, 20)
        preferences.setOptions(AstroAppearanceOptions())
        XCTAssertEqual(preferences.options, AstroAppearanceOptions())
    }

    func testAstroAppearancePalettePresetsHaveDistinctReadableLightAndDarkAccents() throws {
        func luminance(_ rgb: UInt32) -> Double {
            func component(_ shift: UInt32) -> Double {
                let x = Double((rgb >> shift) & 255) / 255.0
                return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * component(16) + 0.7152 * component(8) + 0.0722 * component(0)
        }

        func contrast(_ first: UInt32, _ second: UInt32) -> Double {
            let lhs = luminance(first)
            let rhs = luminance(second)
            return (max(lhs, rhs) + 0.05) / (min(lhs, rhs) + 0.05)
        }

        let presets = AstroAppearancePalettePreset.allCases.filter { $0 != .native }
        XCTAssertEqual(Set(presets), [.harbor, .meadow, .graphite, .ember, .iMessage, .chatGPT])
        for dark in [false, true] {
            var wallpapers = Set<UInt32>()
            var bubbles = Set<UInt32>()
            for preset in presets {
                let palette = try XCTUnwrap(preset.palette(dark: dark))
                XCTAssertTrue(wallpapers.insert(palette.wallpaper).inserted)
                XCTAssertTrue(bubbles.insert(palette.outgoingBubble).inserted)
                XCTAssertGreaterThanOrEqual(contrast(palette.accent, palette.wallpaper), 4.5)
            }
        }
    }

    func testRoundCameraChoiceIsSingleUseAndCanBeCancelled() {
        var selection = AstroRoundCameraSelection()
        XCTAssertNil(selection.consume(configuredFront: nil))
        selection.select(front: false)
        XCTAssertEqual(selection.consume(configuredFront: nil), false)
        XCTAssertNil(selection.consume(configuredFront: nil))
        selection.select(front: true)
        selection.clear()
        XCTAssertNil(selection.consume(configuredFront: nil))
        selection.select(front: false)
        XCTAssertEqual(selection.consume(configuredFront: true), true)
        XCTAssertNil(selection.consume(configuredFront: nil))
    }

    func testRoundZoomSliderClampsInvalidAndOutOfRangeValues() {
        XCTAssertEqual(AstroRoundZoom.clamp(-2.0), 1.0)
        XCTAssertEqual(AstroRoundZoom.clamp(2.75), 2.75)
        XCTAssertEqual(AstroRoundZoom.clamp(5.0), 4.0)
        XCTAssertEqual(AstroRoundZoom.clamp(.nan), 1.0)
    }

    func testTranscriptFormattingOnlyChangesCompletedDisplayWhitespace() {
        let input = "Hello! Next sentence. Dr. Example sent https://example.com at 3.14."
        let expected = "Hello!\nNext sentence.\nDr. Example sent https://example.com at 3.14."
        XCTAssertEqual(AstroTranscriptFormatting.displayText(input, enabled: true, isPending: false), expected)
        XCTAssertEqual(AstroTranscriptFormatting.displayText(input, enabled: true, isPending: true), input)
        XCTAssertEqual(AstroTranscriptFormatting.displayText(input, enabled: false, isPending: false), input)
        XCTAssertEqual(AstroTranscriptFormatting.displayText("Привет! Как дела?", enabled: true, isPending: false), "Привет!\nКак дела?")
        XCTAssertEqual(AstroTranscriptFormatting.displayText("你好。再见！", enabled: true, isPending: false), "你好。\n再见！")
        XCTAssertEqual(AstroTranscriptFormatting.displayText("はい。次です。", enabled: true, isPending: false), "はい。\n次です。")
    }

    func testRoundImportTrimAndCrop() {
        XCTAssertNil(AstroRoundImportGeometry.trim(start: 0, end: 100, duration: .infinity, changingStart: true))
        XCTAssertEqual(AstroRoundImportGeometry.trim(start: 12, end: 100, duration: 130, changingStart: true), 12.0 ..< 72.0)
        XCTAssertEqual(AstroRoundImportGeometry.trim(start: 119, end: 100, duration: 120, changingStart: false), 99.75 ..< 100.0)
        XCTAssertEqual(AstroRoundImportGeometry.trim(start: 0, end: 128, duration: 120, changingStart: false), 60.0 ..< 120.0)
        XCTAssertEqual(AstroRoundImportGeometry.filledFrame(source: CGSize(width: 1920, height: 1080), side: 540, x: 1, y: 0), CGRect(x: -420, y: 0, width: 960, height: 540))
        XCTAssertEqual(AstroRoundImportGeometry.filledFrame(source: CGSize(width: 1080, height: 1920), side: 540, x: 0, y: -1), CGRect(x: 0, y: 0, width: 540, height: 960))
    }

    func testRoundStudioPaddingKeepsVideoInTheCanvas() {
        XCTAssertEqual(AstroRoundImportGeometry.innerFrame(side: 400, padding: 0.1), CGRect(x: 40, y: 40, width: 320, height: 320))
        XCTAssertEqual(AstroRoundImportGeometry.innerFrame(side: 400, padding: 0.9), CGRect(x: 80, y: 80, width: 240, height: 240))
        XCTAssertEqual(AstroRoundImportGeometry.innerFrame(side: 400, padding: .nan), CGRect(x: 0, y: 0, width: 400, height: 400))
    }

    func testFullScreenMusicUsesAvailableListAndPersists() throws {
        XCTAssertEqual(AstroMusicPlayerLayout.listTopInset(availableHeight: 500.0, fullScreen: false), 283.0)
        XCTAssertEqual(AstroMusicPlayerLayout.listTopInset(availableHeight: 500.0, fullScreen: true), 0.0)
        XCTAssertEqual(AstroMusicPlayerLayout.listTopInset(availableHeight: 150.0, fullScreen: false), 0.0)
        let suite = "AstroMusicPlayerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).fullScreenMusicPlayer)
        AstroMediaSettings(defaults: defaults).fullScreenMusicPlayer = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).fullScreenMusicPlayer)
    }

    func testSentPhotoSettingsRespectStockProtectionAndHD() throws {
        XCTAssertNil(AstroPhotoSendEncoding.resolve(size: .standard, quality: .standard, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertNil(AstroPhotoSendEncoding.resolve(size: .compact, quality: .compact, forceHD: true, isOrdinaryPhoto: true))
        XCTAssertNil(AstroPhotoSendEncoding.resolve(size: .detail, quality: .detail, forceHD: false, isOrdinaryPhoto: false))
        let sizeOnly = try XCTUnwrap(AstroPhotoSendEncoding.resolve(size: .compact, quality: .standard, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertEqual(sizeOnly.maximumSide, 960)
        XCTAssertNil(sizeOnly.jpegPercentage)
        let qualityOnly = try XCTUnwrap(AstroPhotoSendEncoding.resolve(size: .standard, quality: .detail, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertNil(qualityOnly.maximumSide)
        XCTAssertEqual(qualityOnly.jpegPercentage, 84)
        let suite = "AstroPhotoSendTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoSize, .standard)
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoQuality, .standard)
        AstroMediaSettings(defaults: defaults).outgoingPhotoSize = .detail
        AstroMediaSettings(defaults: defaults).outgoingPhotoQuality = .compact
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoSize.maximumSide, 2048)
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).outgoingPhotoQuality.jpegPercentage, 48)
    }

    func testSentPhotoKeepsThinPanoramaAndNeverEnlarges() {
        XCTAssertEqual(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 1100, height: 1), maximumSide: 960), CGSize(width: 960, height: 1))
        XCTAssertEqual(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 1, height: 1100), maximumSide: 960), CGSize(width: 1, height: 960))
        XCTAssertEqual(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 12, height: 6), maximumSide: 960), CGSize(width: 12, height: 6))
        XCTAssertNil(AstroPhotoSendEncoding.fittedPixels(for: CGSize(width: 0, height: 6), maximumSide: 960))
    }

    func testOfflineVoiceQueueStartsAtAnchorAndBoundsUniqueNewerItems() throws {
        XCTAssertEqual(AstroOfflineQueueSelection.newer([42, 12, 31, 31, 51, 35, 20], than: 20, maximum: 3), [31, 35, 42])
        XCTAssertEqual(AstroOfflineQueueSelection.newer([5, 6], than: 6, maximum: 60), [])
        XCTAssertEqual(AstroOfflineQueueSelection.newer([5, 6], than: 2, maximum: 0), [])
        XCTAssertTrue(AstroOfflineQueueSelection.authorization(previous: nil, current: true))
        XCTAssertFalse(AstroOfflineQueueSelection.authorization(previous: true, current: false))
        XCTAssertFalse(AstroOfflineQueueSelection.authorization(previous: false, current: true))
        let suite = "AstroOfflineVoiceQueueTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).offlineVoiceQueue)
        AstroMediaSettings(defaults: defaults).offlineVoiceQueue = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).offlineVoiceQueue)
    }

    func testRecentPhotoAcceptsExactlyOneBoundedStillImage() {
        XCTAssertTrue(AstroRecentPhotoPolicy.accepts(byteCount: 1, imageCount: 1))
        XCTAssertTrue(AstroRecentPhotoPolicy.accepts(byteCount: 100_000_000, imageCount: 1))
        XCTAssertFalse(AstroRecentPhotoPolicy.accepts(byteCount: 100_000_001, imageCount: 1))
        XCTAssertFalse(AstroRecentPhotoPolicy.accepts(byteCount: 0, imageCount: 1))
        XCTAssertFalse(AstroRecentPhotoPolicy.accepts(byteCount: 500, imageCount: 2))
    }

    func testMusicHoldKeepsControlsAndScrubberOutOfHitArea() {
        let title = CGRect(x: 44, y: 0, width: 140, height: 40)
        let scrubber = CGRect(x: 0, y: 34, width: 240, height: 6)
        let rateHitSlop = CGRect(x: 168, y: 0, width: 40, height: 40)
        XCTAssertTrue(AstroMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 70, y: 20), titleArea: title, excludedAreas: [scrubber, rateHitSlop]))
        XCTAssertFalse(AstroMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 70, y: 36), titleArea: title, excludedAreas: [scrubber, rateHitSlop]))
        XCTAssertFalse(AstroMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 175, y: 20), titleArea: title, excludedAreas: [scrubber, rateHitSlop]))
        XCTAssertFalse(AstroMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 10, y: 20), titleArea: title, excludedAreas: []))
    }

    func testChatVideoProfilesAreIndependentAndOptIn() throws {
        let suite = "AstroChatVideoProfileTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroMediaSettings(defaults: defaults)
        XCTAssertNil(settings.frontChatVideoProfile.format)
        XCTAssertNil(settings.rearChatVideoProfile.format)
        settings.frontChatVideoProfile = .hd30
        settings.rearChatVideoProfile = .fullHD60
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).frontChatVideoProfile.format?.width, 1280)
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).frontChatVideoProfile.format?.fps, 30)
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).rearChatVideoProfile.format?.height, 1080)
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).rearChatVideoProfile.format?.fps, 60)
        settings.frontChatVideoProfile = .automatic
        XCTAssertNil(settings.frontChatVideoProfile.format)
        XCTAssertEqual(settings.rearChatVideoProfile, .fullHD60)
    }

    func testBottomVideoControlsReserveFooterAndFallBackOnShortScreens() {
        XCTAssertEqual(AstroVideoControlsPlacement.verticalOffset(container: 800, controls: 60, top: 50, reservedBottom: 170, preferBottom: true), 570)
        XCTAssertEqual(AstroVideoControlsPlacement.verticalOffset(container: 200, controls: 60, top: 50, reservedBottom: 170, preferBottom: true), 70)
        XCTAssertEqual(AstroVideoControlsPlacement.verticalOffset(container: 800, controls: 60, top: 50, reservedBottom: 170, preferBottom: false), 370)
    }

    func testCombinedGalleryMergesOnlySharedWindowAndDeduplicates() {
        let entries = AstroGalleryMerge.orderedWindow([10, 20, 32, 90], [20, 21, 28, 40], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, true), hasLater: (true, true))
        XCTAssertEqual(entries, [20, 21, 28, 32, 40])
        let completeHistory = AstroGalleryMerge.orderedWindow([1, 4], [2, 4, 5], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, false), hasLater: (false, false))
        XCTAssertEqual(completeHistory, [1, 2, 4, 5])
        let filteredBoundary = AstroGalleryMerge.orderedWindow([10, 20, 32, 90], [20, 21, 28, 40], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, true), hasLater: (true, true), including: { $0 != 20 && $0 != 40 })
        XCTAssertEqual(filteredBoundary, [21, 28, 32])
    }

    func testMediaCameraDefaultsAndSelectionsPersist() throws {
        let suite = "AstroMediaSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroMediaSettings(defaults: defaults)
        XCTAssertEqual(settings.roundCamera, .front)
        XCTAssertTrue(settings.roundLastUsedFront)
        XCTAssertNil(settings.storyCamera.frontOverride)
        XCTAssertFalse(settings.confirmOutgoingCall)
        XCTAssertNil(settings.roundBitrate.bitsPerSecond)
        settings.roundBitrate = .high
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).roundBitrate.bitsPerSecond, 1_800_000)
        XCTAssertEqual(settings.capturedPhotoJPEG.quality, 0.93)
        XCTAssertFalse(settings.capturedPhotoHD)
        XCTAssertFalse(settings.higherVideoQuality)
        settings.higherVideoQuality = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).higherVideoQuality)
        XCTAssertFalse(settings.galleryPhotoHD)
        settings.capturedPhotoJPEG = .compact
        settings.galleryPhotoHD = true
        XCTAssertEqual(AstroMediaSettings(defaults: defaults).capturedPhotoJPEG.quality, 0.78)
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).galleryPhotoHD)
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).capturedPhotoHD)
        XCTAssertTrue(settings.galleryCamera)
        XCTAssertTrue(settings.galleryLiveCameraPreview)
        settings.galleryLiveCameraPreview = false
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).galleryCamera)
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).galleryLiveCameraPreview)
        XCTAssertFalse(settings.roundBuiltInMicrophone)
        XCTAssertFalse(settings.voiceBuiltInMicrophone)
        settings.roundBuiltInMicrophone = true
        XCTAssertTrue(AstroMediaSettings(defaults: defaults).roundBuiltInMicrophone)
        XCTAssertFalse(AstroMediaSettings(defaults: defaults).voiceBuiltInMicrophone)

        settings.roundCamera = .lastUsed
        settings.roundLastUsedFront = false
        settings.storyCamera = .front
        settings.confirmOutgoingCall = true
        let reopened = AstroMediaSettings(defaults: defaults)
        XCTAssertEqual(reopened.roundCamera.initialFrontCamera(lastUsedFront: reopened.roundLastUsedFront), false)
        XCTAssertEqual(reopened.storyCamera.frontOverride, true)
        XCTAssertTrue(reopened.confirmOutgoingCall)

        settings.roundCamera = .ask
        XCTAssertNil(reopened.roundCamera.initialFrontCamera(lastUsedFront: true))
        defaults.set("unknown", forKey: "AstroGram.roundCamera")
        XCTAssertEqual(reopened.roundCamera, .front)
    }

    func testOpenChatRowAppearanceOnlyChangesForEffectiveOptionsOfItsAccount() throws {
        let suite = "KyoGram.RowAppearance.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroChatEffectsPreferences(defaults: defaults)
        func snapshot(_ account: Int64, reduce: Bool = false, contrast: Bool = false) -> AstroChatEffectsPreferences.RowAppearance {
            preferences.rowAppearance(accountId: account, reduceTransparency: reduce, increaseContrast: contrast)
        }

        let native = snapshot(1)
        for option: AstroChatEffect in [.wallpaperGlow, .winterWallpaper, .hideDeleteParticles, .sendLandingPulse, .risingMessageText, .typingWave] {
            preferences.setEnabled(option, enabled: true, accountId: 1)
        }
        XCTAssertEqual(snapshot(1), native)
        preferences.setEnabled(.bubbleGlow, enabled: true, accountId: 1)
        let glow = snapshot(1)
        XCTAssertNotEqual(glow, native)
        XCTAssertEqual(snapshot(1, reduce: true), native)
        XCTAssertEqual(snapshot(1, contrast: true), native)
        preferences.setEnabled(.messageGlassTint, enabled: true, accountId: 1)
        XCTAssertNotEqual(snapshot(1), glow)
        let tint = snapshot(1)
        preferences.setInlineButtonGlass(.system, accountId: 1)
        XCTAssertNotEqual(snapshot(1), tint)
        let glass = snapshot(1)
        preferences.setInlineButtonGlass(.system, accountId: 1)
        XCTAssertEqual(snapshot(1), glass)
        preferences.setEnabled(.authorMiniAvatar, enabled: true, accountId: 1)
        XCTAssertNotEqual(snapshot(1, reduce: true), native)
        XCTAssertEqual(snapshot(2), native)
        XCTAssertNotEqual(AstroChatEffectsPreferences.rowAppearanceDidChange(accountId: 1),
                          AstroChatEffectsPreferences.rowAppearanceDidChange(accountId: 2))
    }

    func testAstroChatEffectsHonorLocalAccountAndAccessibility() throws {
        let suite = "AstroChatEffects.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertFalse(effects.usesBubbleGlow(accountId: 1, reduceTransparency: false, increaseContrast: false))
        XCTAssertTrue(effects.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: false))
        XCTAssertFalse(effects.usesDeleteParticles(accountId: 1, supported: false, reduceMotion: false))
        XCTAssertFalse(effects.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: true))
        effects.setEnabled(.bubbleGlow, enabled: true, accountId: 1)
        effects.setEnabled(.hideDeleteParticles, enabled: true, accountId: 1)
        let restored = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertTrue(restored.usesBubbleGlow(accountId: 1, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(restored.usesBubbleGlow(accountId: 1, reduceTransparency: true, increaseContrast: false))
        XCTAssertFalse(restored.usesBubbleGlow(accountId: 1, reduceTransparency: false, increaseContrast: true))
        XCTAssertFalse(restored.usesBubbleGlow(accountId: 2, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(restored.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: false))
        XCTAssertTrue(restored.usesDeleteParticles(accountId: 2, supported: true, reduceMotion: false))
        for effect in [AstroChatEffect.sendLandingPulse, .risingMessageText, .typingWave] {
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: false))
            restored.setEnabled(effect, enabled: true, accountId: 1)
            XCTAssertTrue(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: false))
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: true))
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 2, reduceMotion: false))
        }
    }

    func testAstroMessageGlassIsAccountScopedAndHonorsAccessibility() throws {
        let suite = "AstroMessageTint.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: false, increaseContrast: false))
        effects.setEnabled(.messageGlassTint, enabled: true, accountId: 1)
        XCTAssertTrue(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 2, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: true, increaseContrast: false))
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: false, increaseContrast: true))
    }

    func testAstroWallpaperGlowStopsOutsideSafeActiveContext() throws {
        let suite = "AstroWallpaperGlow.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        func plays(_ id: Int64 = 1, compatible: Bool = true, active: Bool = true, accessibility: Bool = false, power: Bool = false) -> Bool {
            return effects.playsWallpaperGlow(accountId: id, compatibleWallpaper: compatible, visibleAndActive: active, accessibilityPrefersStill: accessibility, powerPrefersStill: power)
        }
        XCTAssertFalse(plays())
        effects.setEnabled(.wallpaperGlow, enabled: true, accountId: 1)
        XCTAssertTrue(plays())
        XCTAssertFalse(plays(2))
        XCTAssertFalse(plays(compatible: false))
        XCTAssertFalse(plays(active: false))
        XCTAssertFalse(plays(accessibility: true))
        XCTAssertFalse(plays(power: true))
        XCTAssertFalse(effects.playsWallpaperDecoration(.winterWallpaper, accountId: 1, compatibleWallpaper: true, visibleAndActive: true, accessibilityPrefersStill: false, powerPrefersStill: false))
        effects.setEnabled(.winterWallpaper, enabled: true, accountId: 1)
        XCTAssertTrue(effects.playsWallpaperDecoration(.winterWallpaper, accountId: 1, compatibleWallpaper: true, visibleAndActive: true, accessibilityPrefersStill: false, powerPrefersStill: false))
        XCTAssertFalse(effects.playsWallpaperDecoration(.winterWallpaper, accountId: 1, compatibleWallpaper: true, visibleAndActive: false, accessibilityPrefersStill: false, powerPrefersStill: false))
        XCTAssertEqual(AstroChatEffectsPreferences.winterParticleBirthRate(width: .infinity), 0.0)
        XCTAssertLessThanOrEqual(AstroChatEffectsPreferences.winterParticleBirthRate(width: 10_000.0), 3.0)
        XCTAssertEqual(AstroChatEffectsPreferences.winterLightCount(width: 0.0), 0)
        XCTAssertLessThanOrEqual(AstroChatEffectsPreferences.winterLightCount(width: 10_000.0), 14)
    }

    func testComposerSpringSettlesAxesTogetherWithoutLargeBounceOrSquash() {
        let duration = AstroTextSendMotion.springDuration
        XCTAssertLessThanOrEqual(duration, 0.40)
        XCTAssertLessThanOrEqual(duration * (1 - AstroTextSendMotion.horizontalDurationFraction), 0.07)
        let dampingRatio = AstroTextSendMotion.verticalDamping / (2 * sqrt(AstroTextSendMotion.verticalStiffness))
        XCTAssertEqual(dampingRatio, 1, accuracy: 0.0001)
        XCTAssertGreaterThan(AstroTextSendMotion.minimumBubbleScale, 0.95)
        XCTAssertEqual(AstroTextSendMotion.landingOffset(bubbleHeight: 40), -1.0)
        XCTAssertEqual(AstroTextSendMotion.landingOffset(bubbleHeight: 500), -1.25)
        XCTAssertNil(AstroTextSendMotion.landingOffset(bubbleHeight: .infinity))
        XCTAssertNil(AstroTextSendMotion.landingOffset(bubbleHeight: 0))
    }

    func testAstroMiniAvatarRequiresOptInAndVisibleGroupAuthor() throws {
        let suite = "AstroMiniAvatar.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        effects.setEnabled(.authorMiniAvatar, enabled: true, accountId: 1)
        XCTAssertTrue(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0, hasNativeAvatar: true))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0, hasNativeAvatar: false, hasNativeAvatarHeader: true))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 2, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: false, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 110.0))
        XCTAssertEqual(AstroChatEffectsPreferences.miniAvatarNameWidth(availableAfterStockBadges: 100.0, extraBadgeWidth: 23.0), 44.0)
        XCTAssertNil(AstroChatEffectsPreferences.miniAvatarNameWidth(availableAfterStockBadges: 100.0, extraBadgeWidth: 24.0))
    }

    func testAstroInlineGlassKeepsSemanticAndAccessibleButtonsStock() throws {
        let suite = "AstroInlineGlass.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = AstroChatEffectsPreferences(defaults: defaults)
        XCTAssertEqual(effects.inlineButtonGlass(accountId: 1), .stock)
        for style in [AstroInlineButtonGlass.system, .tinted, .stock] {
            effects.setInlineButtonGlass(style, accountId: 1)
            let restored = AstroChatEffectsPreferences(defaults: defaults)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: false, increaseContrast: false), style)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: false, reduceTransparency: false, increaseContrast: false), .stock)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: true, increaseContrast: false), .stock)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: false, increaseContrast: true), .stock)
            XCTAssertEqual(restored.inlineButtonGlass(accountId: 2), .stock)
        }
    }

    func testAstroPreviewCleanupIsOptInAndClaimsOnlyOncePerInterval() throws {
        let suite = "AstroPreviewCache.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroPreviewCachePreferences(defaults: defaults)
        let now = Date(timeIntervalSince1970: 1_000_000)
        let afterWeek = now.addingTimeInterval(7 * 24 * 60 * 60)
        preferences.setCategories([.videoFirstFrames], accountId: 1)
        XCTAssertTrue(preferences.claimDueCategories(accountId: 1, now: afterWeek).isEmpty)
        preferences.setInterval(.weekly, accountId: 1, now: now)
        XCTAssertTrue(preferences.claimDueCategories(accountId: 1, now: afterWeek.addingTimeInterval(-1)).isEmpty)
        XCTAssertTrue(preferences.claimDueCategories(accountId: 2, now: afterWeek).isEmpty)
        XCTAssertEqual(preferences.claimDueCategories(accountId: 1, now: afterWeek), [.videoFirstFrames])
        XCTAssertTrue(preferences.claimDueCategories(accountId: 1, now: afterWeek).isEmpty)
    }

    func testAstroLocalFoldersNormalizeAndSeparateAccounts() throws {
        let suite = "AstroFolders.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AstroLocalFolders(defaults: defaults)
        var folder = AstroLocalFolder(title: " Work\nToday ", peerIds: [9, 8, 9], requiresOwnerAuthentication: true)
        XCTAssertEqual(store.write(folder, accountId: 1).first?.title, "Work Today")
        XCTAssertEqual(store.folders(accountId: 1).first?.peerIds, [9, 8])
        XCTAssertTrue(store.folders(accountId: 1).first?.requiresOwnerAuthentication == true)
        XCTAssertTrue(store.folders(accountId: 2).isEmpty)
        folder.title = "Renamed"
        XCTAssertEqual(store.write(folder, accountId: 1).map(\.title), ["Renamed"])
        XCTAssertTrue(store.remove(folder.id, accountId: 2).isEmpty)
        XCTAssertEqual(store.folders(accountId: 1).count, 1)
        XCTAssertTrue(store.remove(folder.id, accountId: 1).isEmpty)
    }

    func testAstroAllAccountsKeepsIdenticalPeersInDistinctAccounts() {
        let a = AstroLocalFolders.accountChatKey(accountRecordId: 7, peerId: 90)
        let b = AstroLocalFolders.accountChatKey(accountRecordId: 8, peerId: 90)
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(a, AstroLocalFolders.accountChatKey(accountRecordId: 7, peerId: 90))
    }

    func testAstroSmartFolderFiltersUseOnlyExplicitSignals() {
        XCTAssertTrue(AstroSmartFolder.unreadPrivate.matches(isPrivate: true, unread: true, mentioned: false, lastWasIncoming: false))
        XCTAssertFalse(AstroSmartFolder.unreadPrivate.matches(isPrivate: false, unread: true, mentioned: true, lastWasIncoming: true))
        XCTAssertTrue(AstroSmartFolder.mentions.matches(isPrivate: false, unread: false, mentioned: true, lastWasIncoming: false))
        XCTAssertTrue(AstroSmartFolder.awaitingReply.matches(isPrivate: true, unread: false, mentioned: false, lastWasIncoming: true))
        XCTAssertFalse(AstroSmartFolder.awaitingReply.matches(isPrivate: true, unread: true, mentioned: false, lastWasIncoming: false))
    }

    func testAstroPresentationPreferencesPreserveStockDefaults() throws {
        let suite = "AstroPresentation.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroSettings(defaults: defaults)
        XCTAssertFalse(preferences.classicSettingsAppearance)
        XCTAssertTrue(preferences.showStoryRepostAction)
        preferences.classicSettingsAppearance = true
        preferences.showStoryRepostAction = false
        XCTAssertTrue(AstroSettings(defaults: defaults).classicSettingsAppearance)
        XCTAssertFalse(AstroSettings(defaults: defaults).showStoryRepostAction)
    }

    func testAstroLocalRoutesAreAnAllowlistWithoutNavigationParameters() {
        XCTAssertNil(AstroLocalRoute(url: "https://settings"))
        XCTAssertEqual(AstroLocalRoute.scheme, "kyogram")
        for scheme in [AstroLocalRoute.scheme, "astrogram"] {
            XCTAssertEqual(AstroLocalRoute(url: "\(scheme)://settings"), .settings)
            XCTAssertEqual(AstroLocalRoute(url: "\(scheme)://history"), .history)
            XCTAssertEqual(AstroLocalRoute(url: "\(scheme.uppercased())://PROFILE/"), .profile)
            XCTAssertEqual(AstroLocalRoute(url: "\(scheme)://chat-list"), .chatList)
            XCTAssertEqual(AstroLocalRoute(url: "\(scheme)://power"), .power)
            for path in ["unknown", "history?account=2", "settings?account=2", "settings#profile",
                         "user@settings", "settings:443", "%73ettings", "settings/child", "/settings"] {
                XCTAssertNil(AstroLocalRoute(url: "\(scheme)://\(path)"), path)
            }
        }
    }

    func testAstroBotNoticesAreOptInAndIsolateAccountAndBot() throws {
        let suite = "AstroBotNotice.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroBotNoticePreferences(defaults: defaults)
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        preferences.setEnabled(true, accountId: 1)
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 1, botId: 3))
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 4, botId: 2))
        preferences.setEnabled(true, accountId: 4)
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 4, botId: 2))
        preferences.setEnabled(false, accountId: 1)
        preferences.setEnabled(true, accountId: 1)
        XCTAssertTrue(preferences.markShownIfNeeded(accountId: 1, botId: 2))
        XCTAssertFalse(preferences.markShownIfNeeded(accountId: 4, botId: 2))
    }

    func testAstroRenderBudgetPreservesElapsedTimeAndLowerClientRequests() {
        XCTAssertEqual(AstroPowerPreferences.boundedDisplayFPS(screen: 120, requested: 24, cap: 60), 24)
        XCTAssertEqual(AstroPowerPreferences.boundedDisplayFPS(screen: 120, requested: 60, cap: 30), 30)
        XCTAssertEqual(AstroPowerPreferences.callbackDuration(requested: 1.0 / 60.0, elapsed: 1.0 / 30.0, constrained: true), 1.0 / 30.0)
        XCTAssertEqual(AstroPowerPreferences.callbackDuration(requested: 1.0 / 60.0, elapsed: 1.0 / 30.0, constrained: false), 1.0 / 60.0)
    }

    func testAstroPowerBudgetsOnlyReduceOptionalWork() throws {
        let suite = "AstroPowerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroPowerPreferences(defaults: defaults)
        XCTAssertNil(preferences.requestedFPS(thermal: .critical))
        XCTAssertTrue(preferences.allowsSpeculativeStoryLoading(inForeground: false, thermal: .critical))
        preferences[.cap60] = true
        XCTAssertEqual(preferences.requestedFPS(thermal: .nominal), 60)
        preferences[.thermalAdaptation] = true
        XCTAssertEqual(preferences.requestedFPS(thermal: .serious), 45)
        XCTAssertEqual(preferences.requestedFPS(thermal: .critical), 30)
        preferences[.pauseBackgroundPreviewLoading] = true
        XCTAssertFalse(preferences.allowsSpeculativeStoryLoading(inForeground: false, thermal: .nominal))
        XCTAssertTrue(preferences.allowsSpeculativeStoryLoading(inForeground: true, thermal: .nominal))
        preferences[.protectAtCriticalHeat] = true
        XCTAssertFalse(preferences.allowsSpeculativeStoryLoading(inForeground: true, thermal: .critical))
        XCTAssertTrue(preferences.allowsSpeculativeStoryLoading(inForeground: true, thermal: .serious))
    }

    func testAstroProfileDecorationsRequireExistingContentAndRespectAccessibility() throws {
        let suite = "AstroProfileDecoration.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = AstroProfilePreferences(defaults: defaults)
        for option in AstroProfileDecoration.allCases {
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
            profile.setDecoration(option, enabled: true, accountRecordId: 1)
            XCTAssertTrue(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: false, reduceTransparency: false, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: true, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: true))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 2, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
        }
    }

    func testAstroProfileBubblesRequireVisibleOwnActiveAndUnlockedProfile() throws {
        let suite = "AstroOwnProfileBubbles.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = AstroProfilePreferences(defaults: defaults)
        func plays(_ id: Int64 = 10, ownVisible: Bool = true, unlockedActivePrimary: Bool = true, accessibility: Bool = false, power: Bool = false) -> Bool {
            return profile.playsOwnProfileBubbles(accountRecordId: id, ownVisibleProfile: ownVisible, primaryActiveAndUnlocked: unlockedActivePrimary, accessibilityPrefersStill: accessibility, powerPrefersStill: power)
        }
        XCTAssertFalse(plays())
        profile.setDecoration(.floatingBubbles, enabled: true, accountRecordId: 10)
        XCTAssertTrue(plays())
        XCTAssertFalse(plays(11))
        XCTAssertFalse(plays(ownVisible: false))
        XCTAssertFalse(plays(unlockedActivePrimary: false))
        XCTAssertFalse(plays(accessibility: true))
        XCTAssertFalse(plays(power: true))
        XCTAssertTrue(AstroProfilePreferences.floatingBubbleLayout(size: .zero).isEmpty)
        XCTAssertTrue(AstroProfilePreferences.floatingBubbleLayout(size: CGSize(width: CGFloat.infinity, height: 100.0)).isEmpty)
        let bounds = CGRect(x: 0.0, y: 0.0, width: 150.0, height: 62.0)
        let bubbles = AstroProfilePreferences.floatingBubbleLayout(size: bounds.size)
        XCTAssertEqual(bubbles.count, 4)
        for bubble in bubbles {
            XCTAssertTrue(bounds.contains(bubble.insetBy(dx: 0.0, dy: -7.0)))
        }
    }

    func testAstroProfileBubbleRegionStaysInAvatarBand() {
        let band = CGRect(x: 12.0, y: 0.0, width: 364.0, height: 0.0)
        let avatar = CGRect(x: 144.0, y: 78.0, width: 100.0, height: 100.0)
        XCTAssertEqual(
            AstroProfilePreferences.floatingBubbleRegion(horizontalBand: band, avatarFrame: avatar, navigationBottom: 92.0),
            CGRect(x: 12.0, y: 94.0, width: 364.0, height: 84.0)
        )
        XCTAssertNil(AstroProfilePreferences.floatingBubbleRegion(horizontalBand: band, avatarFrame: avatar, navigationBottom: 155.0))
        XCTAssertNil(AstroProfilePreferences.floatingBubbleRegion(horizontalBand: CGRect(x: 0.0, y: 0.0, width: 100.0, height: 0.0), avatarFrame: avatar, navigationBottom: 92.0))
    }

    func testAstroProfileBubbleHostBlocksBeforeUIKitStateUpdatesAndRecovers() {
        var host = AstroProfileBubbleHostActivity()
        XCTAssertFalse(host.allowsMotion(currentWindowVisible: true, currentSceneActive: true))
        host.reset(windowVisible: true, sceneActive: true)
        XCTAssertTrue(host.allowsMotion(currentWindowVisible: true, currentSceneActive: true))

        host.setSceneActive(false)
        XCTAssertFalse(host.allowsMotion(currentWindowVisible: true, currentSceneActive: true))
        host.setSceneActive(true)
        XCTAssertFalse(host.allowsMotion(currentWindowVisible: true, currentSceneActive: false))
        host.setWindowVisible(false)
        XCTAssertFalse(host.allowsMotion(currentWindowVisible: true, currentSceneActive: true))
        host.setWindowVisible(true)
        XCTAssertFalse(host.allowsMotion(currentWindowVisible: false, currentSceneActive: true))
        XCTAssertTrue(host.allowsMotion(currentWindowVisible: true, currentSceneActive: true))

        host.reset(windowVisible: false, sceneActive: false)
        XCTAssertFalse(host.allowsMotion(currentWindowVisible: true, currentSceneActive: true))
    }

    func testAstroAvatarRingUsesAnInnerAccentIndependentlyOfStories() throws {
        let suite = "AstroProfileRing.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = AstroProfilePreferences(defaults: defaults)
        func uses(_ account: Int64 = 8, own: Bool = true, story: Bool = false, expanded: Bool = false, accessibility: Bool = false) -> Bool {
            return profile.usesOwnPhotoAccentRing(accountRecordId: account, hasOwnPhoto: own, hasStoryIndicator: story, isExpanded: expanded, reduceTransparency: accessibility, increaseContrast: accessibility)
        }
        XCTAssertFalse(uses())
        profile.setDecoration(.avatarRing, enabled: true, accountRecordId: 8)
        XCTAssertTrue(uses())
        XCTAssertFalse(uses(9))
        XCTAssertFalse(uses(own: false))
        XCTAssertTrue(uses(story: true))
        XCTAssertFalse(uses(expanded: true))
        XCTAssertFalse(uses(accessibility: true))
    }

    func testAstroProfileSplitIdentifiersPreserveOlderChoicesIndependently() throws {
        let suite = "KyoProfileMetadata.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = AstroProfilePreferences(defaults: defaults)
        XCTAssertFalse(profile[.peerId])
        XCTAssertFalse(profile[.photoDataCenter])
        defaults.set(true, forKey: "AstroGram.profile.identifiers")
        XCTAssertTrue(profile[.peerId])
        XCTAssertTrue(profile[.photoDataCenter])
        profile[.peerId] = false
        XCTAssertFalse(profile[.peerId])
        XCTAssertTrue(profile[.photoDataCenter])
        profile[.photoDataCenter] = false
        profile[.peerId] = true
        XCTAssertTrue(profile[.peerId])
        XCTAssertFalse(profile[.photoDataCenter])
    }

    func testAstroProfileIdentifiersOnlyShowSelectedExistingValues() throws {
        let suite = "KyoProfileIdentifierRows.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = AstroProfilePreferences(defaults: defaults)
        func rows(photoDC: Int? = 4, secret: Bool = false) -> [AstroProfilePreferences.Identifier] {
            return profile.identifiers(peerId: 3001, photoDataCenter: photoDC, isSecretChat: secret)
        }
        XCTAssertEqual(rows(), [])
        profile[.peerId] = true
        XCTAssertEqual(rows(), [.peerId(3001)])
        profile[.photoDataCenter] = true
        XCTAssertEqual(rows(), [.peerId(3001), .photoDataCenter(4)])
        XCTAssertEqual(rows(photoDC: nil), [.peerId(3001)])
        XCTAssertEqual(rows(photoDC: 0), [.peerId(3001)])
        XCTAssertEqual(rows(secret: true), [])
        profile[.peerId] = false
        XCTAssertEqual(rows(), [.photoDataCenter(4)])
    }

    func testAstroProfileCompactBubbleBandLeavesRoomForMotion() {
        for height: CGFloat in [34.0, 40.0, 55.0, 62.0, 89.0] {
            let band = CGRect(x: 0, y: 0, width: 240, height: height)
            let bubbles = AstroProfilePreferences.floatingBubbleLayout(size: band.size)
            XCTAssertEqual(bubbles.count, 4)
            XCTAssertTrue(bubbles.allSatisfy { band.contains($0.insetBy(dx: 0, dy: -7.0)) })
        }
        XCTAssertTrue(AstroProfilePreferences.floatingBubbleLayout(size: CGSize(width: 240, height: 25)).isEmpty)
    }

    func testAstroBlankStoredProfileAliasesUseNativeHeaderWithoutRewritingDefaults() throws {
        let suite = "AstroProfileAliasLegacy.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroProfilePreferences(defaults: defaults)
        let key = "AstroGram.profile.localAlias.101"

        for raw in [" \n ", "\u{1160}", "\u{3164}\u{fe0e}", "\u{200d}\u{fe0f}"] {
            defaults.set(raw, forKey: key)
            XCTAssertNil(preferences.alias(accountId: 101))
            let headerAlias = preferences.ownHeaderAlias(accountId: 101, viewedPeerId: 101, isOwnProfileSurface: true)
            XCTAssertNil(headerAlias)
            XCTAssertEqual(headerAlias ?? "Account name", "Account name")
            XCTAssertEqual(defaults.string(forKey: key), raw)
        }

        // Explicitly editing a stale value may remove it; simply reading the legacy key may not.
        preferences.setAlias(" \u{3164} ", accountId: 101)
        XCTAssertNil(defaults.object(forKey: key))
    }

    func testAstroLocalAliasKeepsMeaningfulWhitespaceAndEmojiScalars() throws {
        let suite = "AstroProfileAliasUnicode.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroProfilePreferences(defaults: defaults)
        let key = "AstroGram.profile.localAlias.101"
        let name = "A  ❤\u{fe0e} 👩🏿‍🚀"
        preferences.setAlias("  \(name)\n", accountId: 101)
        XCTAssertEqual(defaults.string(forKey: key)?.unicodeScalars.map(\.value), name.unicodeScalars.map(\.value))
        XCTAssertEqual(preferences.ownHeaderAlias(accountId: 101, viewedPeerId: 101, isOwnProfileSurface: true)?.unicodeScalars.map(\.value), name.unicodeScalars.map(\.value))
        XCTAssertNil(preferences.ownHeaderAlias(accountId: 101, viewedPeerId: 99, isOwnProfileSurface: true))

        let legacy = "\u{3164}Name"
        defaults.set(legacy, forKey: key)
        XCTAssertEqual(preferences.ownHeaderAlias(accountId: 101, viewedPeerId: 101, isOwnProfileSurface: true), legacy)
        XCTAssertEqual(defaults.string(forKey: key), legacy)
    }

    func testAstroProfileAliasIsLocalAndAccountScoped() throws {
        let suite = "AstroProfileTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroProfilePreferences(defaults: defaults)
        preferences.setAlias("  Test\nName  ", accountId: 1)
        XCTAssertEqual(preferences.alias(accountId: 1), "Test Name")
        XCTAssertEqual(preferences.ownHeaderAlias(accountId: 1, viewedPeerId: 1, isOwnProfileSurface: true), "Test Name")
        XCTAssertNil(preferences.ownHeaderAlias(accountId: 1, viewedPeerId: 1, isOwnProfileSurface: false))
        XCTAssertNil(preferences.ownHeaderAlias(accountId: 1, viewedPeerId: 2, isOwnProfileSurface: true))
        XCTAssertNil(preferences.alias(accountId: 2))
        preferences.setAlias(String(repeating: "👩🏿‍🚀", count: 60), accountId: 1)
        XCTAssertEqual(preferences.alias(accountId: 1)?.count, 48)
        preferences.setAlias(" \n ", accountId: 1)
        XCTAssertNil(preferences.alias(accountId: 1))
    }

    func testAstroTelegramRegistrationMonthValidation() {
        let month = AstroProfilePreferences.registrationMonth("12.2022")
        XCTAssertEqual(month?.monthIndex, 11)
        XCTAssertEqual(month?.yearSince1900, 122)
        XCTAssertNil(AstroProfilePreferences.registrationMonth(nil))
        XCTAssertNil(AstroProfilePreferences.registrationMonth("0.2022"))
        XCTAssertNil(AstroProfilePreferences.registrationMonth("13.2022"))
        XCTAssertNil(AstroProfilePreferences.registrationMonth("12.-2147483648"))
    }

    func testAstroReadingChatRowsRequireRoomAndRespectNativeTextMeasurements() throws {
        let suite = "AstroChatListReadingRows.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroChatListPreferences(defaults: defaults)
        XCTAssertFalse(preferences.appearance.readingRows)
        preferences[.readingRows] = true
        XCTAssertTrue(AstroChatListPreferences(defaults: defaults).appearance.readingRows)
        XCTAssertFalse(preferences.appearance.compactRows)
        XCTAssertFalse(preferences.appearance.compactPreview)

        XCTAssertFalse(AstroChatListReadingFooter.canUse(contentWidth: 119.0, timeWidth: 33.0, nativeStatusWidth: 24.0))
        XCTAssertFalse(AstroChatListReadingFooter.canUse(contentWidth: 130.0, timeWidth: 100.0, nativeStatusWidth: 24.0))
        XCTAssertFalse(AstroChatListReadingFooter.canUse(contentWidth: 240.0, timeWidth: 0.0, nativeStatusWidth: 0.0))
        XCTAssertTrue(AstroChatListReadingFooter.canUse(contentWidth: 240.0, timeWidth: 100.0, nativeStatusWidth: 40.0))
        let ordinary = try XCTUnwrap(AstroChatListReadingFooter.layout(nativeBodyHeight: 75.0, visibleContentBottom: 59.0, timeHeight: 14.0, nativeAccessoryHeight: 24.0, fontSize: 17.0))
        let large = try XCTUnwrap(AstroChatListReadingFooter.layout(nativeBodyHeight: 116.0, visibleContentBottom: 130.0, timeHeight: 28.0, nativeAccessoryHeight: 24.0, fontSize: 26.0))
        XCTAssertGreaterThanOrEqual(ordinary.top, 75.0)
        XCTAssertGreaterThan(large.top, 130.0)
        XCTAssertGreaterThanOrEqual(large.height, 28.0)
        XCTAssertGreaterThan(large.rowHeight, large.top + large.height)
        XCTAssertNil(AstroChatListReadingFooter.layout(nativeBodyHeight: .infinity, visibleContentBottom: 50.0, timeHeight: 14.0, nativeAccessoryHeight: 24.0, fontSize: 17.0))
    }

    func testChatRowSwipePolicyRoundTrip() throws {
        let suite = "KyoGram.ChatRowSwipe.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroChatListPreferences(defaults: defaults)
        func policy() -> AstroChatListSwipePolicy {
            return AstroChatListPreferences(defaults: defaults).appearance.swipePolicy
        }
        XCTAssertEqual(policy(), .standard)
        XCTAssertTrue(policy().allows(isDelete: true))
        settings[.hideDeleteSwipe] = true
        XCTAssertEqual(policy(), .withoutDelete)
        XCTAssertFalse(policy().allows(isDelete: true))
        XCTAssertTrue(policy().allows(isDelete: false))
        settings[.disableSwipes] = true
        XCTAssertEqual(policy(), .disabled)
        XCTAssertFalse(policy().allows(isDelete: true))
        XCTAssertFalse(policy().allows(isDelete: false))
        settings[.disableSwipes] = false
        XCTAssertEqual(policy(), .withoutDelete)
        settings[.hideDeleteSwipe] = false
        XCTAssertEqual(policy(), .standard)
    }

    func testAstroChatRowPreviewLimitsAndAuthorFormatting() {
        for allowsSecond in [false, true] {
            XCTAssertEqual(AstroChatListRowSizing.previewLines(singleLine: true, expanded: true, nativeAllowsSecondLine: allowsSecond), 1)
            XCTAssertEqual(AstroChatListRowSizing.previewLines(singleLine: true, expanded: false, nativeAllowsSecondLine: allowsSecond), 1)
            XCTAssertEqual(AstroChatListRowSizing.previewLines(singleLine: false, expanded: true, nativeAllowsSecondLine: allowsSecond), 3)
            XCTAssertEqual(AstroChatListRowSizing.previewLines(singleLine: false, expanded: false, nativeAllowsSecondLine: allowsSecond), allowsSecond ? 2 : 1)
        }
        let role = NSAttributedString.Key("role")
        let author = NSAttributedString(string: "Sender", attributes: [role: "author"])
        let preview = NSAttributedString(string: "message", attributes: [role: "spoiler"])
        let result = AstroChatListRowSizing.inlinePreview(author: author, preview: preview)
        XCTAssertEqual(result.string, "Sender: message")
        XCTAssertEqual(result.attribute(role, at: 6, effectiveRange: nil) as? String, "author")
        XCTAssertEqual(result.attribute(role, at: 8, effectiveRange: nil) as? String, "spoiler")
        XCTAssertEqual(AstroChatListRowSizing.inlinePreview(author: author, preview: nil).string, "Sender")
        XCTAssertEqual(AstroChatListRowSizing.inlinePreview(author: NSAttributedString(string: ""), preview: preview).string, "message")
    }

    func testAstroChatRowFitsItsMeasuredTextAndOnlyMovesDateOnCollision() {
        let fit = AstroChatListRowSizing.needsDateFooter
        XCTAssertFalse(fit(1, 120.0, 120.0))
        XCTAssertTrue(fit(1, 121.0, 120.0))
        XCTAssertTrue(fit(2, 180.0, 120.0))
        XCTAssertTrue(fit(3, 180.0, 120.0))
        let height = AstroChatListRowSizing.bodyHeight
        // Measured text, not the selected maximum: a single-line reply only needs the avatar height.
        XCTAssertEqual(height(43.0, 60.0, 6.0, 0.0), 72.0)
        XCTAssertEqual(height(43.0, 47.0, 4.0, 0.0), 55.0)
        XCTAssertEqual(height(83.0, 60.0, 6.0, 0.0), 89.0)
        // Larger system fonts or an actual badge/button must not be clipped.
        XCTAssertEqual(height(139.0, 60.0, 9.0, 0.0), 148.0)
        XCTAssertEqual(height(43.0, 47.0, 4.0, 78.0), 78.0)
        XCTAssertEqual(height(20.0, 25.0, 4.0, 0.0), 44.0)
    }

    func testAstroChatListPreferencesPersistAndScopeRememberedFolderByAccount() throws {
        let suite = "AstroChatListTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroChatListPreferences(defaults: defaults)
        XCTAssertFalse(preferences[.hideAllChatsTab])
        XCTAssertFalse(preferences.appearance.compactRows)
        preferences[.compactRows] = true
        preferences[.rememberFolder] = true
        preferences.rememberSelection(42, accountId: 1)
        XCTAssertTrue(AstroChatListPreferences(defaults: defaults).appearance.compactRows)
        XCTAssertEqual(preferences.rememberedSelection(accountId: 1), 42)
        XCTAssertNil(preferences.rememberedSelection(accountId: 2))
        preferences[.rememberFolder] = false
        XCTAssertNil(preferences.rememberedSelection(accountId: 1))
        preferences.rememberSelection(7, accountId: 2)
        preferences[.rememberFolder] = true
        XCTAssertNil(preferences.rememberedSelection(accountId: 2))
        preferences.clearRememberedSelection(accountId: 1)
        XCTAssertNil(preferences.rememberedSelection(accountId: 1))
    }

    func testAstroChatListUsesAvailableFolderAndTruncatesByGrapheme() {
        XCTAssertEqual(AstroChatListPreferences.startingSelection(saved: 42, available: [3, 42]), 42)
        XCTAssertEqual(AstroChatListPreferences.startingSelection(saved: 99, available: [3, 42]), 3)
        XCTAssertEqual(AstroChatListPreferences.startingSelection(saved: 99, available: []), AstroChatListPreferences.allChatsId)
        XCTAssertEqual(AstroChatListPreferences.compactTitle("👩🏿‍🚀🚂x", maxCharacters: 2), "👩🏿‍🚀…")
        XCTAssertEqual(AstroChatListPreferences.compactTitle("Work"), "Work")
    }

    func testStorageModeRequestPersistsAndCanBeCleared() throws {
        let suite = "AstroStorageModeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertNil(settings.storageModeRequest)
        settings.storageModeRequest = .shared
        XCTAssertEqual(AstroSettings(defaults: defaults).storageModeRequest, .shared)
        settings.storageModeRequest = nil
        XCTAssertNil(AstroSettings(defaults: defaults).storageModeRequest)
    }

    func testPasscodeMigrationCopiesAndRollsBackOnlyNewItems() throws {
        let credential = Data("{\"version\":1,\"id\":\"test\"}".utf8)
        let source = ["credential": credential, "device": Data("device".utf8)]
        var target: [String: Data] = ["device": Data("device".utf8)]
        let rollback = try astroCopyPasscodeItems(readSource: { source[$0] }, readDestination: { target[$0] }, writeDestination: { target[$0] = $1 }, deleteDestination: { target.removeValue(forKey: $0) })
        XCTAssertEqual(target["credential"], credential)
        rollback()
        XCTAssertNil(target["credential"])
        XCTAssertEqual(target["device"], source["device"])
    }

    func testPasscodeMigrationRefusesConflictsAndBiometrics() throws {
        let credential = Data("{\"version\":1,\"id\":\"test\"}".utf8)
        let biometric = Data("{\"version\":1,\"id\":\"test\",\"biometricAccount\":\"biometric.test\"}".utf8)
        var writes = 0
        XCTAssertThrowsError(try astroCopyPasscodeItems(readSource: { $0 == "credential" ? credential : nil }, readDestination: { $0 == "credential" ? Data("other".utf8) : nil }, writeDestination: { _, _ in writes += 1 }, deleteDestination: { _ in })) { error in
            XCTAssertEqual(error as? AstroPasscodeMigrationError, .destinationConflict)
        }
        XCTAssertThrowsError(try astroCopyPasscodeItems(readSource: { $0 == "credential" ? biometric : nil }, readDestination: { _ in nil }, writeDestination: { _, _ in writes += 1 }, deleteDestination: { _ in })) { error in
            XCTAssertEqual(error as? AstroPasscodeMigrationError, .biometricMigrationUnavailable)
        }
        XCTAssertEqual(writes, 0)
    }
    func testSharedMigrationRetainsStandaloneCopyAndPinsSharedIdentity() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("group/app", isDirectory: true)
        let scope = UUID().uuidString
        let old = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.test", sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }, makeScope: { scope })
        let database = old.baseURL.appendingPathComponent("telegram-data/database")
        try FileManager.default.createDirectory(at: database.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("session".utf8).write(to: database)
        let legacyMarker = old.baseURL.appendingPathComponent(".storage-identity")
        try Data("standalone-keychain-namespace".utf8).write(to: legacyMarker)
        var migrated = false
        try AstroStartupStorage.migrateStandaloneToShared(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available }, migrateKeychain: { sourceScope, group, sharedScope in
            XCTAssertEqual(sourceScope, scope)
            XCTAssertEqual(group, "group.test")
            XCTAssertNotNil(UUID(uuidString: sharedScope))
            migrated = true
            return { XCTFail("Committed migration must not roll back Keychain") }
        })
        XCTAssertTrue(migrated)
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
        XCTAssertEqual(try Data(contentsOf: shared.appendingPathComponent("telegram-data/database")), Data("session".utf8))
        XCTAssertTrue(FileManager.default.fileExists(atPath: legacyMarker.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.appendingPathComponent(".storage-identity").path))
        let reopened = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(reopened.mode, .shared)
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGram/.storage-identity.standalone").path))
        try AstroStartupStorage.restoreMode(.standalone, applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(try AstroStartupStorage.currentMode(applicationSupportURL: support), .standalone)
        try AstroStartupStorage.restoreMode(.shared, applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(try AstroStartupStorage.currentMode(applicationSupportURL: support), .shared)
        XCTAssertThrowsError(try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .identityMissing }))
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
    }

    func testSharedMigrationFailureKeepsStandaloneIdentityAndDatabase() throws {
        enum Failure: Error { case keychain }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("group/app", isDirectory: true)
        let scope = UUID().uuidString
        let old = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.test", sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }, makeScope: { scope })
        let database = old.baseURL.appendingPathComponent("telegram-data/database")
        try FileManager.default.createDirectory(at: database.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("session".utf8).write(to: database)
        XCTAssertThrowsError(try AstroStartupStorage.migrateStandaloneToShared(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available }, migrateKeychain: { _, _, _ in throw Failure.keychain }))
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.path))
        XCTAssertEqual(try Data(contentsOf: database), Data("session".utf8))
        let reopened = try AstroStartupStorage.resolve(applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.test", sharedKeychainAccessGroup: "group.test", keychainAccess: { _, _, _ in .available })
        XCTAssertEqual(reopened.mode, .standalone)
    }
    func testStorageCopyPreservesSourceAndRefusesExistingDestination() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source", isDirectory: true)
        let destination = root.appendingPathComponent("shared/data", isDirectory: true)
        try FileManager.default.createDirectory(at: source.appendingPathComponent("nested"), withIntermediateDirectories: true)
        let payload = Data("account state".utf8)
        try payload.write(to: source.appendingPathComponent("nested/database"))
        try astroCopyStorage(source: source, destination: destination)
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("nested/database")), payload)
        XCTAssertEqual(try Data(contentsOf: source.appendingPathComponent("nested/database")), payload)
        XCTAssertThrowsError(try astroCopyStorage(source: source, destination: destination)) { error in
            XCTAssertEqual(error as? AstroStorageCopyError, .destinationExists)
        }
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("nested/database")), payload)
    }

    func testStorageCopyVerifiesFilesAcrossMultipleChunks() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source")
        let destination = root.appendingPathComponent("destination")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        let payload = Data(repeating: 0x5a, count: 3 * 1024 * 1024 + 17)
        try payload.write(to: source.appendingPathComponent("database"))
        try astroCopyStorage(source: source, destination: destination)
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("database")), payload)
        XCTAssertEqual(try Data(contentsOf: source.appendingPathComponent("database")), payload)
    }

    func testStorageCopySkipsOnlyBroadcastNamedPipes() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source")
        let broadcast = source.appendingPathComponent("telegram-data/broadcast-coordination")
        let destination = root.appendingPathComponent("destination")
        try FileManager.default.createDirectory(at: broadcast, withIntermediateDirectories: true)
        let pipe = broadcast.appendingPathComponent("0-audio-123")
        XCTAssertEqual(mkfifo(pipe.path, 0o600), 0)
        try Data("keep".utf8).write(to: broadcast.appendingPathComponent("ordinary"))
        try astroCopyStorage(source: source, destination: destination)
        XCTAssertTrue(FileManager.default.fileExists(atPath: pipe.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.appendingPathComponent("telegram-data/broadcast-coordination/0-audio-123").path))
        XCTAssertEqual(try Data(contentsOf: destination.appendingPathComponent("telegram-data/broadcast-coordination/ordinary")), Data("keep".utf8))
        XCTAssertEqual(mkfifo(source.appendingPathComponent("unexpected-pipe").path, 0o600), 0)
        let secondDestination = root.appendingPathComponent("second-destination")
        XCTAssertThrowsError(try astroCopyStorage(source: source, destination: secondDestination))
        XCTAssertFalse(FileManager.default.fileExists(atPath: secondDestination.path))
    }

    func testStorageCopyRejectsSymbolicLinksWithoutPublishingDestination() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source", isDirectory: true)
        let destination = root.appendingPathComponent("shared/data", isDirectory: true)
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: source.appendingPathComponent("link"), withDestinationURL: root)
        XCTAssertThrowsError(try astroCopyStorage(source: source, destination: destination))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
    }
    func testExtendedBackgroundDefaultsOffAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.extendedBackgroundNotifications)
        settings.extendedBackgroundNotifications = true
        XCTAssertTrue(AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))).extendedBackgroundNotifications)
    }
    func testBackgroundNotificationsDefaultOffAndPersist() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.backgroundNotifications)
        settings.backgroundNotifications = true
        XCTAssertTrue(AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))).backgroundNotifications)
        settings.backgroundNotifications = false
        XCTAssertFalse(settings.backgroundNotifications)
    }

    func testHiddenNavigationDefaultsOffAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.hideTabBar)
        settings.hideTabBar = true
        XCTAssertTrue(AstroSettings(defaults: defaults).hideTabBar)
        settings.hideTabBar = false
        XCTAssertFalse(settings.hideTabBar)
    }

    func testHiddenNavRemainsReachableWhenRestoringSettingsAndReturningToChats() throws {
        let suite = "KyoGram.Tests.RootDock.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertNil(settings.rootDockHiddenOverride(isChatsSelected: true))
        XCTAssertNil(settings.rootDockHiddenOverride(isChatsSelected: false))

        settings.hideTabBar = true
        // App starts on the restored Settings tab after switching accounts.
        let restored = AstroSettings(defaults: defaults)
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: false), false)
        XCTAssertTrue(restored.hideTabBar)
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: true), true)
        // A shortcut later opens Settings again, with a way back.
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: false), false)
        XCTAssertEqual(restored.rootDockHiddenOverride(isChatsSelected: true), true)

        settings.hideTabBar = false
        XCTAssertNil(restored.rootDockHiddenOverride(isChatsSelected: false))
        XCTAssertNil(restored.rootDockHiddenOverride(isChatsSelected: true))
    }

    func testRecentOnlineObservationRejectsStaleAndFutureActivity() {
        XCTAssertTrue(AstroSettings.isRecentOnlineObservation(activityTimestamp: 1_000, now: 1_000))
        XCTAssertTrue(AstroSettings.isRecentOnlineObservation(activityTimestamp: 970, now: 1_000))
        XCTAssertFalse(AstroSettings.isRecentOnlineObservation(activityTimestamp: 969, now: 1_000))
        XCTAssertFalse(AstroSettings.isRecentOnlineObservation(activityTimestamp: 1_001, now: 1_000))
        XCTAssertFalse(AstroSettings.isRecentOnlineObservation(activityTimestamp: .min, now: .max))
    }

    func testObservedEventSettingsAreAccountScopedAndRetainLegacyChoice() throws {
        let suite = "AstroSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertTrue(settings.saveObservedActivity(accountId: 1))
        XCTAssertTrue(settings.saveReadDates(accountId: 2))
        settings.saveObservedActivity = false
        settings.saveReadDates = false
        XCTAssertFalse(settings.saveObservedActivity(accountId: 1))
        XCTAssertFalse(settings.saveReadDates(accountId: 2))
        settings.setSaveObservedActivity(true, accountId: 1)
        settings.setSaveReadDates(true, accountId: 2)
        let restored = AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertTrue(restored.saveObservedActivity(accountId: 1))
        XCTAssertFalse(restored.saveObservedActivity(accountId: 2))
        XCTAssertFalse(restored.saveReadDates(accountId: 1))
        XCTAssertTrue(restored.saveReadDates(accountId: 2))
    }

    func testObservedActivityAndReadDatesDefaultOnAndPersistExplicitChoices() throws {
        let suite = "AstroSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertTrue(settings.saveObservedActivity)
        XCTAssertTrue(settings.saveReadDates)
        settings.saveObservedActivity = false
        settings.saveReadDates = false
        let restored = AstroSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertFalse(restored.saveObservedActivity)
        XCTAssertFalse(restored.saveReadDates)
    }

    func testStoryCameraSwipeDefaultsEnabledAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertFalse(settings.disableStorySwipe)
        settings.disableStorySwipe = true
        XCTAssertTrue(AstroSettings(defaults: defaults).disableStorySwipe)
        settings.disableStorySwipe = false
        XCTAssertFalse(settings.disableStorySwipe)
    }

    func testTranslationProviderDefaultsToTelegramAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroSettings(defaults: defaults)
        XCTAssertEqual(settings.translationProvider, .telegram)
        for provider in [AstroTranslationProvider.google, .system, .telegram] {
            settings.translationProvider = provider
            XCTAssertEqual(AstroSettings(defaults: defaults).translationProvider, provider)
        }
    }
    func testStartupStorageKeepsSharedModeWhenAppGroupAndKeychainAreAvailable() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        let storage = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { group, _, _ in
                XCTAssertEqual(group, "TEAMID.org.astrogram.tests")
                return .available
            }
        )

        XCTAssertEqual(storage.mode, .shared)
        XCTAssertEqual(storage.baseURL, shared)
        XCTAssertNil(storage.privateKeychainScope)
        XCTAssertFalse(storage.usesPrivateKeychain)
        XCTAssertFalse(storage.standaloneNoticePending)
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGram/.storage-identity").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGramStandalone/telegram-data").path))
    }

    func testSharedStoragePinsTheConfiguredGroupAndFailsClosedWhenItChangesOrDisappears() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared/AstroGram/org.astrogram.tests", isDirectory: true)
        var keychainAvailable = true

        let first = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { group, _, _ in
                XCTAssertEqual(group, "TEAMID.org.astrogram.tests")
                return keychainAvailable ? .available : .missingEntitlement
            }
        )
        XCTAssertEqual(first.mode, .shared)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
        let sentinel = shared.appendingPathComponent("sentinel")
        try Data([1, 2, 3]).write(to: sentinel)

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: root.appendingPathComponent("shared/AstroGram/changed", isDirectory: true),
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .sharedStorageUnavailable)
        }

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.changed",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .sharedStorageUnavailable)
        }

        keychainAvailable = false
        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.profile.allowed",
            sharedKeychainAccessGroup: nil,
            keychainAccess: { _, _, _ in .missingEntitlement }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .sharedStorageUnavailable)
        }
        XCTAssertEqual(try Data(contentsOf: sentinel), Data([1, 2, 3]))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent("AstroGramStandalone/telegram-data").path))
    }

    func testSharedReopenAfterUnlockRequiresOriginalContainerAndDoesNotMutateData() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let identity = support.appendingPathComponent("AstroGram/.storage-identity")
        let database = shared.appendingPathComponent("telegram-data", isDirectory: true)
        try fm.createDirectory(at: database, withIntermediateDirectories: true)
        let sentinel = database.appendingPathComponent("sentinel")
        let bytes = Data("existing data".utf8)
        try bytes.write(to: sentinel)

        let group = "group.example.tests"
        let accessGroup = "TEST.example.tests"
        _ = try AstroStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: group,
            sharedKeychainAccessGroup: accessGroup, keychainAccess: { _, _, _ in .available }
        )
        let originalIdentity = try Data(contentsOf: identity)
        var probes = 0
        var probeResult = AstroKeychainAccess.failure(-25308)
        func reopen(_ container: URL?, groupIdentifier: String, keychainGroup: String?) throws -> AstroStartupStorage {
            return try AstroStartupStorage.resolve(
                applicationSupportURL: support, sharedContainerURL: container, groupIdentifier: groupIdentifier,
                sharedKeychainAccessGroup: keychainGroup, keychainAccess: { checkedGroup, scope, create in
                    probes += 1
                    XCTAssertEqual(checkedGroup, accessGroup)
                    XCTAssertNil(scope)
                    XCTAssertFalse(create)
                    return probeResult
                }, requiredExistingMode: .shared, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
            )
        }

        let otherContainer = root.appendingPathComponent("other", isDirectory: true)
        for (container, groupID, keychainGroup) in [
            (nil as URL?, group, accessGroup as String?), (otherContainer, group, accessGroup),
            (shared, "group.example.other", accessGroup), (shared, group, nil)
        ] {
            XCTAssertThrowsError(try reopen(container, groupIdentifier: groupID, keychainGroup: keychainGroup)) {
                XCTAssertEqual($0 as? AstroStartupStorageError, .sharedStorageUnavailable)
            }
        }
        XCTAssertEqual(probes, 0)
        let failures: [(AstroKeychainAccess, AstroStartupStorageError)] = [
            // A second unlock/foreground signal while still locked must not open another store.
            (.failure(-25308), .keychain(-25308)), (.failure(-25308), .keychain(-25308)),
            (.failure(-25291), .keychain(-25291)),
            (.missingEntitlement, .sharedStorageUnavailable), (.identityMissing, .sharedStorageUnavailable)
        ]
        for (result, expected) in failures {
            probeResult = result
            XCTAssertThrowsError(try reopen(shared, groupIdentifier: group, keychainGroup: accessGroup)) {
                XCTAssertEqual($0 as? AstroStartupStorageError, expected)
            }
        }
        probeResult = .available
        let recovered = try reopen(shared, groupIdentifier: group, keychainGroup: accessGroup)
        XCTAssertEqual(probes, failures.count + 1)
        XCTAssertEqual(recovered.mode, .shared)
        XCTAssertEqual(recovered.baseURL, shared)
        XCTAssertFalse(recovered.usesPrivateKeychain)
        XCTAssertEqual(try Data(contentsOf: identity), originalIdentity)
        XCTAssertEqual(try Data(contentsOf: sentinel), bytes)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: support.path), ["AstroGram"])
        XCTAssertFalse(fm.fileExists(atPath: otherContainer.path))
    }

    func testSharedReopenNeverCreatesStorageWhenIdentityIsNotVisible() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        try fm.createDirectory(at: shared, withIntermediateDirectories: true)
        let marker = shared.appendingPathComponent("sentinel")
        let bytes = Data("existing shared store".utf8)
        try bytes.write(to: marker)
        for container in [nil, shared] {
            XCTAssertThrowsError(try AstroStartupStorage.resolve(
                applicationSupportURL: support, sharedContainerURL: container, groupIdentifier: "group.example.tests",
                sharedKeychainAccessGroup: "TEST.example.tests",
                keychainAccess: { _, _, _ in XCTFail("Retry probed without an identity"); return .available },
                requiredExistingMode: .shared, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
            )) {
                XCTAssertEqual($0 as? AstroStartupStorageError, .sharedStorageUnavailable)
            }
            XCTAssertFalse(fm.fileExists(atPath: support.path))
            XCTAssertEqual(try Data(contentsOf: marker), bytes)
        }
    }

    func testSharedReopenNeverSwitchesAStandaloneIdentity() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let existing = try AstroStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: nil, groupIdentifier: "group.example.tests",
            sharedKeychainAccessGroup: nil, keychainAccess: { _, _, _ in .available }
        )
        let marker = existing.baseURL.appendingPathComponent("sentinel")
        let bytes = Data("standalone data".utf8)
        try bytes.write(to: marker)
        let identity = support.appendingPathComponent("AstroGram/.storage-identity")
        let originalIdentity = try Data(contentsOf: identity)
        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.example.tests",
            sharedKeychainAccessGroup: "TEST.example.tests",
            keychainAccess: { _, _, _ in XCTFail("Shared retry probed a standalone identity"); return .available },
            requiredExistingMode: .shared, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
        )) {
            XCTAssertEqual($0 as? AstroStartupStorageError, .sharedStorageUnavailable)
        }
        XCTAssertEqual(try Data(contentsOf: identity), originalIdentity)
        XCTAssertEqual(try Data(contentsOf: marker), bytes)
        XCTAssertFalse(fm.fileExists(atPath: shared.path))

        var checked = 0
        let recovered = try AstroStartupStorage.resolve(
            applicationSupportURL: support, sharedContainerURL: shared, groupIdentifier: "group.example.tests",
            sharedKeychainAccessGroup: "TEST.example.tests", keychainAccess: { group, scope, create in
                checked += 1
                XCTAssertNil(group)
                XCTAssertNotNil(scope)
                XCTAssertEqual(scope, existing.privateKeychainScope)
                XCTAssertFalse(create)
                return .available
            }, requiredExistingMode: .standalone, makeScope: { XCTFail("Retry created a new scope"); return UUID().uuidString }
        )
        XCTAssertEqual(checked, 1)
        XCTAssertEqual(recovered.mode, .standalone)
        XCTAssertEqual(recovered.baseURL, existing.baseURL)
        XCTAssertEqual(try Data(contentsOf: identity), originalIdentity)
        XCTAssertEqual(try Data(contentsOf: marker), bytes)
        XCTAssertFalse(fm.fileExists(atPath: shared.path))
    }

    func testStandaloneStoragePersistsIdentityAndDoesNotSwitchBackToShared() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        let scope = UUID().uuidString
        var standaloneIdentityExists = false
        let standalone = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { group, scope, create in
                if group != nil { return .missingEntitlement }
                guard scope != nil else { return .available }
                if create {
                    standaloneIdentityExists = true
                    return .available
                }
                return standaloneIdentityExists ? .available : .identityMissing
            },
            makeScope: { scope }
        )
        XCTAssertEqual(standalone.mode, .standalone)
        XCTAssertEqual(standalone.privateKeychainScope, scope)
        XCTAssertTrue(standalone.standaloneNoticePending)
        XCTAssertTrue(standalone.usesPrivateKeychain)

        let database = standalone.baseURL.appendingPathComponent("telegram-data", isDirectory: true)
        try FileManager.default.createDirectory(at: database, withIntermediateDirectories: true)
        let sentinel = database.appendingPathComponent("sentinel")
        try Data([1, 2, 3]).write(to: sentinel)
        try standalone.acknowledgeStandaloneNotice()

        let restarted = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, scope, _ in scope == nil || standaloneIdentityExists ? .available : .identityMissing }
        )
        XCTAssertEqual(restarted.mode, .standalone)
        XCTAssertEqual(restarted.baseURL, standalone.baseURL)
        XCTAssertEqual(restarted.privateKeychainScope, scope)
        XCTAssertFalse(restarted.standaloneNoticePending)
        XCTAssertEqual(try Data(contentsOf: sentinel), Data([1, 2, 3]))
    }

    func testStartupStorageFailsClosedForTransientKeychainErrorsAndCorruptIdentity() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let shared = root.appendingPathComponent("shared", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .failure(-25308) }
        ))
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.path))

        _ = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        )
        try Data("corrupt".utf8).write(to: support.appendingPathComponent("AstroGram/.storage-identity"), options: .atomic)
        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: shared,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        ))
    }

    func testStandaloneDatabaseWithoutIdentityIsNeverAssignedANewKeychainScope() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let database = support.appendingPathComponent("AstroGramStandalone/telegram-data", isDirectory: true)
        try FileManager.default.createDirectory(at: database, withIntermediateDirectories: true)

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available }
        ))
    }

    func testStandaloneStorageFailsClosedWhenKeychainIdentityDisappears() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let support = root.appendingPathComponent("support", isDirectory: true)
        let scope = UUID().uuidString
        _ = try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .available },
            makeScope: { scope }
        )

        XCTAssertThrowsError(try AstroStartupStorage.resolve(
            applicationSupportURL: support,
            sharedContainerURL: nil,
            groupIdentifier: "group.org.astrogram.tests",
            sharedKeychainAccessGroup: "TEAMID.org.astrogram.tests",
            keychainAccess: { _, _, _ in .identityMissing }
        )) { error in
            XCTAssertEqual(error as? AstroStartupStorageError, .keychainIdentityMissing)
        }
    }

}
