import KyoSettings
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest

final class KyoSettingsTests: XCTestCase {
    func testKyoAppearanceIsOptInRestorableAndExportable() throws {
        let suite = "KyoAppearance.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoAppearancePreferences(defaults: defaults)
        XCTAssertEqual(preferences.options, KyoAppearanceOptions())
        XCTAssertNil(preferences.options.preset.palette(dark: false))
        XCTAssertNil(preferences.options.bubbleShape.corners(preset: .native))

        let selected = KyoAppearanceOptions(preset: .meadow, accent: .violet, bubbleShape: .compact, senderColors: .neutral)
        preferences.setOptions(selected)
        XCTAssertEqual(KyoAppearancePreferences(defaults: defaults).options, selected)
        XCTAssertEqual(selected.resolved(increaseContrast: false), selected)
        XCTAssertEqual(selected.resolved(increaseContrast: true), KyoAppearanceOptions())
        XCTAssertEqual(preferences.options, selected)

        let data = try JSONEncoder().encode(selected)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(Set(object.keys), ["preset", "accent", "bubbleShape", "senderColors"])
        XCTAssertEqual(try JSONDecoder().decode(KyoAppearanceOptions.self, from: data), selected)
        XCTAssertEqual(selected.bubbleShape.corners(preset: .meadow)?.main, 8)
        XCTAssertEqual(KyoAppearanceBubbleShape.preset.corners(preset: .meadow)?.main, 20)
        preferences.setOptions(KyoAppearanceOptions())
        XCTAssertEqual(preferences.options, KyoAppearanceOptions())
    }

    func testKyoAppearancePalettePresetsHaveDistinctReadableLightAndDarkAccents() throws {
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

        let presets = KyoAppearancePalettePreset.allCases.filter { $0 != .native }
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
        var selection = KyoRoundCameraSelection()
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
        XCTAssertEqual(KyoRoundZoom.clamp(-2.0), 1.0)
        XCTAssertEqual(KyoRoundZoom.clamp(2.75), 2.75)
        XCTAssertEqual(KyoRoundZoom.clamp(5.0), 4.0)
        XCTAssertEqual(KyoRoundZoom.clamp(.nan), 1.0)
    }

    func testTranscriptFormattingOnlyChangesCompletedDisplayWhitespace() {
        let input = "Hello! Next sentence. Dr. Example sent https://example.com at 3.14."
        let expected = "Hello!\nNext sentence.\nDr. Example sent https://example.com at 3.14."
        XCTAssertEqual(KyoTranscriptFormatting.displayText(input, enabled: true, isPending: false), expected)
        XCTAssertEqual(KyoTranscriptFormatting.displayText(input, enabled: true, isPending: true), input)
        XCTAssertEqual(KyoTranscriptFormatting.displayText(input, enabled: false, isPending: false), input)
        XCTAssertEqual(KyoTranscriptFormatting.displayText("Привет! Как дела?", enabled: true, isPending: false), "Привет!\nКак дела?")
        XCTAssertEqual(KyoTranscriptFormatting.displayText("你好。再见！", enabled: true, isPending: false), "你好。\n再见！")
        XCTAssertEqual(KyoTranscriptFormatting.displayText("はい。次です。", enabled: true, isPending: false), "はい。\n次です。")
    }

    func testRoundImportTrimAndCrop() {
        XCTAssertNil(KyoRoundImportGeometry.trim(start: 0, end: 100, duration: .infinity, changingStart: true))
        XCTAssertEqual(KyoRoundImportGeometry.trim(start: 12, end: 100, duration: 130, changingStart: true), 12.0 ..< 72.0)
        XCTAssertEqual(KyoRoundImportGeometry.trim(start: 119, end: 100, duration: 120, changingStart: false), 99.75 ..< 100.0)
        XCTAssertEqual(KyoRoundImportGeometry.trim(start: 0, end: 128, duration: 120, changingStart: false), 60.0 ..< 120.0)
        XCTAssertEqual(KyoRoundImportGeometry.filledFrame(source: CGSize(width: 1920, height: 1080), side: 540, x: 1, y: 0), CGRect(x: -420, y: 0, width: 960, height: 540))
        XCTAssertEqual(KyoRoundImportGeometry.filledFrame(source: CGSize(width: 1080, height: 1920), side: 540, x: 0, y: -1), CGRect(x: 0, y: 0, width: 540, height: 960))
    }

    func testRoundStudioPaddingKeepsVideoInTheCanvas() {
        XCTAssertEqual(KyoRoundImportGeometry.innerFrame(side: 400, padding: 0.1), CGRect(x: 40, y: 40, width: 320, height: 320))
        XCTAssertEqual(KyoRoundImportGeometry.innerFrame(side: 400, padding: 0.9), CGRect(x: 80, y: 80, width: 240, height: 240))
        XCTAssertEqual(KyoRoundImportGeometry.innerFrame(side: 400, padding: .nan), CGRect(x: 0, y: 0, width: 400, height: 400))
    }

    func testFullScreenMusicUsesAvailableListAndPersists() throws {
        XCTAssertEqual(KyoMusicPlayerLayout.listTopInset(availableHeight: 500.0, fullScreen: false), 283.0)
        XCTAssertEqual(KyoMusicPlayerLayout.listTopInset(availableHeight: 500.0, fullScreen: true), 0.0)
        XCTAssertEqual(KyoMusicPlayerLayout.listTopInset(availableHeight: 150.0, fullScreen: false), 0.0)
        let suite = "KyoMusicPlayerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(KyoMediaSettings(defaults: defaults).fullScreenMusicPlayer)
        KyoMediaSettings(defaults: defaults).fullScreenMusicPlayer = true
        XCTAssertTrue(KyoMediaSettings(defaults: defaults).fullScreenMusicPlayer)

        let media = KyoMediaSettings(defaults: defaults)
        XCTAssertFalse(media.appleMusicPlayerUI)
        XCTAssertTrue(media.appleMusicLyricsEnabled)
        XCTAssertTrue(media.appleMusicLyricsWordEmulation)
        XCTAssertTrue(media.appleMusicAutoArtwork)
        XCTAssertTrue(media.keepAudioPlayingInBackground)

        media.appleMusicPlayerUI = true
        media.appleMusicLyricsEnabled = false
        media.appleMusicLyricsWordEmulation = false
        media.appleMusicAutoArtwork = false
        media.keepAudioPlayingInBackground = false

        let restored = KyoMediaSettings(defaults: defaults)
        XCTAssertTrue(restored.appleMusicPlayerUI)
        XCTAssertFalse(restored.appleMusicLyricsEnabled)
        XCTAssertFalse(restored.appleMusicLyricsWordEmulation)
        XCTAssertFalse(restored.appleMusicAutoArtwork)
        XCTAssertFalse(restored.keepAudioPlayingInBackground)
    }

    func testPlaylistRebuildKeepsFullScreenAndReorderableListsFlush() {
        let size = CGSize(width: 390, height: 844)
        for fullScreen in [false, true] {
            for canReorder in [false, true] {
                let list = KyoMusicPlayerLayout.playlistLayout(size: size, headerBottom: 92, controlsHeight: 252, fullScreen: fullScreen, canReorder: canReorder)
                XCTAssertEqual(list.frame, CGRect(x: 0, y: 92, width: 390, height: 500))
                XCTAssertEqual(list.topInset, fullScreen || canReorder ? 0 : 283)
                let short = KyoMusicPlayerLayout.playlistLayout(size: size, headerBottom: 92, controlsHeight: 800, fullScreen: fullScreen, canReorder: canReorder)
                XCTAssertEqual(short.frame.height, 0)
                XCTAssertEqual(short.topInset, 0)
            }
        }
    }

    func testSentPhotoSettingsRespectStockProtectionAndHD() throws {
        XCTAssertNil(KyoPhotoSendEncoding.resolve(size: .standard, quality: .standard, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertNil(KyoPhotoSendEncoding.resolve(size: .compact, quality: .compact, forceHD: true, isOrdinaryPhoto: true))
        XCTAssertNil(KyoPhotoSendEncoding.resolve(size: .detail, quality: .detail, forceHD: false, isOrdinaryPhoto: false))
        let sizeOnly = try XCTUnwrap(KyoPhotoSendEncoding.resolve(size: .compact, quality: .standard, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertEqual(sizeOnly.maximumSide, 960)
        XCTAssertNil(sizeOnly.jpegPercentage)
        let qualityOnly = try XCTUnwrap(KyoPhotoSendEncoding.resolve(size: .standard, quality: .detail, forceHD: false, isOrdinaryPhoto: true))
        XCTAssertNil(qualityOnly.maximumSide)
        XCTAssertEqual(qualityOnly.jpegPercentage, 84)
        let suite = "KyoPhotoSendTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).outgoingPhotoSize, .standard)
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).outgoingPhotoQuality, .standard)
        KyoMediaSettings(defaults: defaults).outgoingPhotoSize = .detail
        KyoMediaSettings(defaults: defaults).outgoingPhotoQuality = .compact
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).outgoingPhotoSize.maximumSide, 2048)
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).outgoingPhotoQuality.jpegPercentage, 48)
    }

    func testSentPhotoKeepsThinPanoramaAndNeverEnlarges() {
        XCTAssertEqual(KyoPhotoSendEncoding.fittedPixels(for: CGSize(width: 1100, height: 1), maximumSide: 960), CGSize(width: 960, height: 1))
        XCTAssertEqual(KyoPhotoSendEncoding.fittedPixels(for: CGSize(width: 1, height: 1100), maximumSide: 960), CGSize(width: 1, height: 960))
        XCTAssertEqual(KyoPhotoSendEncoding.fittedPixels(for: CGSize(width: 12, height: 6), maximumSide: 960), CGSize(width: 12, height: 6))
        XCTAssertNil(KyoPhotoSendEncoding.fittedPixels(for: CGSize(width: 0, height: 6), maximumSide: 960))
    }

    func testOfflineVoiceQueueStartsAtAnchorAndBoundsUniqueNewerItems() throws {
        XCTAssertEqual(KyoOfflineQueueSelection.newer([42, 12, 31, 31, 51, 35, 20], than: 20, maximum: 3), [31, 35, 42])
        XCTAssertEqual(KyoOfflineQueueSelection.newer([5, 6], than: 6, maximum: 60), [])
        XCTAssertEqual(KyoOfflineQueueSelection.newer([5, 6], than: 2, maximum: 0), [])
        XCTAssertTrue(KyoOfflineQueueSelection.authorization(previous: nil, current: true))
        XCTAssertFalse(KyoOfflineQueueSelection.authorization(previous: true, current: false))
        XCTAssertFalse(KyoOfflineQueueSelection.authorization(previous: false, current: true))
        let suite = "KyoOfflineVoiceQueueTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(KyoMediaSettings(defaults: defaults).offlineVoiceQueue)
        KyoMediaSettings(defaults: defaults).offlineVoiceQueue = true
        XCTAssertTrue(KyoMediaSettings(defaults: defaults).offlineVoiceQueue)
    }

    func testRecentPhotoAcceptsExactlyOneBoundedStillImage() {
        XCTAssertTrue(KyoRecentPhotoPolicy.accepts(byteCount: 1, imageCount: 1))
        XCTAssertTrue(KyoRecentPhotoPolicy.accepts(byteCount: 100_000_000, imageCount: 1))
        XCTAssertFalse(KyoRecentPhotoPolicy.accepts(byteCount: 100_000_001, imageCount: 1))
        XCTAssertFalse(KyoRecentPhotoPolicy.accepts(byteCount: 0, imageCount: 1))
        XCTAssertFalse(KyoRecentPhotoPolicy.accepts(byteCount: 500, imageCount: 2))
    }

    func testMusicHoldKeepsControlsAndScrubberOutOfHitArea() {
        let title = CGRect(x: 44, y: 0, width: 140, height: 40)
        let scrubber = CGRect(x: 0, y: 34, width: 240, height: 6)
        let rateHitSlop = CGRect(x: 168, y: 0, width: 40, height: 40)
        XCTAssertTrue(KyoMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 70, y: 20), titleArea: title, excludedAreas: [scrubber, rateHitSlop]))
        XCTAssertFalse(KyoMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 70, y: 36), titleArea: title, excludedAreas: [scrubber, rateHitSlop]))
        XCTAssertFalse(KyoMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 175, y: 20), titleArea: title, excludedAreas: [scrubber, rateHitSlop]))
        XCTAssertFalse(KyoMusicQuickControlPolicy.acceptsHold(at: CGPoint(x: 10, y: 20), titleArea: title, excludedAreas: []))
    }

    func testChatVideoProfilesAreIndependentAndOptIn() throws {
        let suite = "KyoChatVideoProfileTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoMediaSettings(defaults: defaults)
        XCTAssertNil(settings.frontChatVideoProfile.format)
        XCTAssertNil(settings.rearChatVideoProfile.format)
        settings.frontChatVideoProfile = .hd30
        settings.rearChatVideoProfile = .fullHD60
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).frontChatVideoProfile.format?.width, 1280)
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).frontChatVideoProfile.format?.fps, 30)
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).rearChatVideoProfile.format?.height, 1080)
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).rearChatVideoProfile.format?.fps, 60)
        settings.frontChatVideoProfile = .automatic
        XCTAssertNil(settings.frontChatVideoProfile.format)
        XCTAssertEqual(settings.rearChatVideoProfile, .fullHD60)
    }

    func testBottomVideoControlsReserveFooterAndFallBackOnShortScreens() {
        XCTAssertEqual(KyoVideoControlsPlacement.verticalOffset(container: 800, controls: 60, top: 50, reservedBottom: 170, preferBottom: true), 570)
        XCTAssertEqual(KyoVideoControlsPlacement.verticalOffset(container: 200, controls: 60, top: 50, reservedBottom: 170, preferBottom: true), 70)
        XCTAssertEqual(KyoVideoControlsPlacement.verticalOffset(container: 800, controls: 60, top: 50, reservedBottom: 170, preferBottom: false), 370)
    }

    func testCombinedGalleryMergesOnlySharedWindowAndDeduplicates() {
        let entries = KyoGalleryMerge.orderedWindow([10, 20, 32, 90], [20, 21, 28, 40], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, true), hasLater: (true, true))
        XCTAssertEqual(entries, [20, 21, 28, 32, 40])
        let completeHistory = KyoGalleryMerge.orderedWindow([1, 4], [2, 4, 5], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, false), hasLater: (false, false))
        XCTAssertEqual(completeHistory, [1, 2, 4, 5])
        let filteredBoundary = KyoGalleryMerge.orderedWindow([10, 20, 32, 90], [20, 21, 28, 40], indexedBy: { $0 }, identifiedBy: { $0 }, hasEarlier: (false, true), hasLater: (true, true), including: { $0 != 20 && $0 != 40 })
        XCTAssertEqual(filteredBoundary, [21, 28, 32])
    }

    func testMediaCameraDefaultsAndSelectionsPersist() throws {
        let suite = "KyoMediaSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoMediaSettings(defaults: defaults)
        XCTAssertEqual(settings.roundCamera, .front)
        XCTAssertTrue(settings.roundLastUsedFront)
        XCTAssertNil(settings.storyCamera.frontOverride)
        XCTAssertFalse(settings.confirmOutgoingCall)
        XCTAssertNil(settings.roundBitrate.bitsPerSecond)
        settings.roundBitrate = .high
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).roundBitrate.bitsPerSecond, 1_800_000)
        XCTAssertEqual(settings.capturedPhotoJPEG.quality, 0.93)
        XCTAssertFalse(settings.capturedPhotoHD)
        XCTAssertFalse(settings.higherVideoQuality)
        settings.higherVideoQuality = true
        XCTAssertTrue(KyoMediaSettings(defaults: defaults).higherVideoQuality)
        XCTAssertFalse(settings.galleryPhotoHD)
        settings.capturedPhotoJPEG = .compact
        settings.galleryPhotoHD = true
        XCTAssertEqual(KyoMediaSettings(defaults: defaults).capturedPhotoJPEG.quality, 0.78)
        XCTAssertTrue(KyoMediaSettings(defaults: defaults).galleryPhotoHD)
        XCTAssertFalse(KyoMediaSettings(defaults: defaults).capturedPhotoHD)
        XCTAssertTrue(settings.galleryCamera)
        XCTAssertTrue(settings.galleryLiveCameraPreview)
        settings.galleryLiveCameraPreview = false
        XCTAssertTrue(KyoMediaSettings(defaults: defaults).galleryCamera)
        XCTAssertFalse(KyoMediaSettings(defaults: defaults).galleryLiveCameraPreview)
        XCTAssertFalse(settings.roundBuiltInMicrophone)
        XCTAssertFalse(settings.voiceBuiltInMicrophone)
        settings.roundBuiltInMicrophone = true
        XCTAssertTrue(KyoMediaSettings(defaults: defaults).roundBuiltInMicrophone)
        XCTAssertFalse(KyoMediaSettings(defaults: defaults).voiceBuiltInMicrophone)

        settings.roundCamera = .lastUsed
        settings.roundLastUsedFront = false
        settings.storyCamera = .front
        settings.confirmOutgoingCall = true
        let reopened = KyoMediaSettings(defaults: defaults)
        XCTAssertEqual(reopened.roundCamera.initialFrontCamera(lastUsedFront: reopened.roundLastUsedFront), false)
        XCTAssertEqual(reopened.storyCamera.frontOverride, true)
        XCTAssertTrue(reopened.confirmOutgoingCall)

        settings.roundCamera = .ask
        XCTAssertNil(reopened.roundCamera.initialFrontCamera(lastUsedFront: true))
        defaults.set("unknown", forKey: "KyoGram.roundCamera")
        XCTAssertEqual(reopened.roundCamera, .front)
    }

    func testOpenChatRowAppearanceOnlyChangesForEffectiveOptionsOfItsAccount() throws {
        let suite = "KyoGram.RowAppearance.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoChatEffectsPreferences(defaults: defaults)
        func snapshot(_ account: Int64, reduce: Bool = false, contrast: Bool = false) -> KyoChatEffectsPreferences.RowAppearance {
            preferences.rowAppearance(accountId: account, reduceTransparency: reduce, increaseContrast: contrast)
        }

        let native = snapshot(1)
        for option: KyoChatEffect in [.wallpaperGlow, .winterWallpaper, .hideDeleteParticles, .sendLandingPulse, .risingMessageText, .typingWave] {
            preferences.setEnabled(option, enabled: true, accountId: 1)
        }
        XCTAssertEqual(snapshot(1), native)
        preferences.setEnabled(.bubbleGlow, enabled: true, accountId: 1)
        let glow = snapshot(1)
        XCTAssertNotEqual(glow, native)
        let outline = snapshot(1, reduce: true)
        XCTAssertNotEqual(outline, native)
        XCTAssertNotEqual(outline, glow)
        XCTAssertEqual(snapshot(1, contrast: true), outline)
        XCTAssertEqual(snapshot(1, reduce: true, contrast: true), outline)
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
        XCTAssertNotEqual(KyoChatEffectsPreferences.rowAppearanceDidChange(accountId: 1),
                          KyoChatEffectsPreferences.rowAppearanceDidChange(accountId: 2))
    }

    func testKyoChatEffectsHonorLocalAccountAndAccessibility() throws {
        let suite = "KyoChatEffects.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = KyoChatEffectsPreferences(defaults: defaults)
        XCTAssertEqual(effects.bubbleGlowStyle(accountId: 1, reduceTransparency: false, increaseContrast: false), .off)
        XCTAssertTrue(effects.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: false))
        XCTAssertFalse(effects.usesDeleteParticles(accountId: 1, supported: false, reduceMotion: false))
        XCTAssertFalse(effects.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: true))
        effects.setEnabled(.bubbleGlow, enabled: true, accountId: 1)
        effects.setEnabled(.hideDeleteParticles, enabled: true, accountId: 1)
        let restored = KyoChatEffectsPreferences(defaults: defaults)
        XCTAssertEqual(restored.bubbleGlowStyle(accountId: 1, reduceTransparency: false, increaseContrast: false), .softHalo)
        XCTAssertEqual(restored.bubbleGlowStyle(accountId: 1, reduceTransparency: true, increaseContrast: false), .solidOutline)
        XCTAssertEqual(restored.bubbleGlowStyle(accountId: 1, reduceTransparency: false, increaseContrast: true), .solidOutline)
        XCTAssertEqual(restored.bubbleGlowStyle(accountId: 2, reduceTransparency: false, increaseContrast: false), .off)
        XCTAssertFalse(restored.usesDeleteParticles(accountId: 1, supported: true, reduceMotion: false))
        XCTAssertTrue(restored.usesDeleteParticles(accountId: 2, supported: true, reduceMotion: false))
        for effect in [KyoChatEffect.sendLandingPulse, .risingMessageText, .typingWave] {
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: false))
            restored.setEnabled(effect, enabled: true, accountId: 1)
            XCTAssertTrue(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: false))
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 1, reduceMotion: true))
            XCTAssertFalse(restored.usesMotionEffect(effect, accountId: 2, reduceMotion: false))
        }
    }

    func testKyoMessageGlassIsAccountScopedAndHonorsAccessibility() throws {
        let suite = "KyoMessageTint.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = KyoChatEffectsPreferences(defaults: defaults)
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: false, increaseContrast: false))
        effects.setEnabled(.messageGlassTint, enabled: true, accountId: 1)
        XCTAssertTrue(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 2, reduceTransparency: false, increaseContrast: false))
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: true, increaseContrast: false))
        XCTAssertFalse(effects.usesMessageGlassTint(accountId: 1, reduceTransparency: false, increaseContrast: true))
    }

    func testKyoWallpaperGlowStopsOutsideSafeActiveContext() throws {
        let suite = "KyoWallpaperGlow.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = KyoChatEffectsPreferences(defaults: defaults)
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
        XCTAssertEqual(KyoChatEffectsPreferences.winterParticleBirthRate(width: .infinity), 0.0)
        XCTAssertLessThanOrEqual(KyoChatEffectsPreferences.winterParticleBirthRate(width: 10_000.0), 3.0)
        XCTAssertEqual(KyoChatEffectsPreferences.winterLightCount(width: 0.0), 0)
        XCTAssertLessThanOrEqual(KyoChatEffectsPreferences.winterLightCount(width: 10_000.0), 14)
    }

    func testComposerSpringSettlesAxesTogetherWithoutLargeBounceOrSquash() {
        let duration = KyoTextSendMotion.springDuration
        XCTAssertLessThanOrEqual(duration, 0.40)
        XCTAssertLessThanOrEqual(duration * (1 - KyoTextSendMotion.horizontalDurationFraction), 0.07)
        let dampingRatio = KyoTextSendMotion.verticalDamping / (2 * sqrt(KyoTextSendMotion.verticalStiffness))
        XCTAssertEqual(dampingRatio, 1, accuracy: 0.0001)
        XCTAssertGreaterThan(KyoTextSendMotion.minimumBubbleScale, 0.95)
        XCTAssertEqual(KyoTextSendMotion.landingOffset(bubbleHeight: 40), -1.0)
        XCTAssertEqual(KyoTextSendMotion.landingOffset(bubbleHeight: 500), -1.25)
        XCTAssertNil(KyoTextSendMotion.landingOffset(bubbleHeight: .infinity))
        XCTAssertNil(KyoTextSendMotion.landingOffset(bubbleHeight: 0))
    }

    func testKyoMiniAvatarRequiresOptInAndVisibleGroupAuthor() throws {
        let suite = "KyoMiniAvatar.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = KyoChatEffectsPreferences(defaults: defaults)
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        effects.setEnabled(.authorMiniAvatar, enabled: true, accountId: 1)
        XCTAssertTrue(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0, hasNativeAvatar: true))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0, hasNativeAvatar: false, hasNativeAvatarHeader: true))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 2, hasVisibleDirectGroupAuthor: true, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: false, availableWidth: 180.0))
        XCTAssertFalse(effects.showsAuthorMiniAvatar(accountId: 1, hasVisibleDirectGroupAuthor: true, availableWidth: 110.0))
        XCTAssertEqual(KyoChatEffectsPreferences.miniAvatarNameWidth(availableAfterStockBadges: 100.0, extraBadgeWidth: 23.0), 44.0)
        XCTAssertNil(KyoChatEffectsPreferences.miniAvatarNameWidth(availableAfterStockBadges: 100.0, extraBadgeWidth: 24.0))
    }

    func testKyoInlineGlassKeepsSemanticAndAccessibleButtonsStock() throws {
        let suite = "KyoInlineGlass.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let effects = KyoChatEffectsPreferences(defaults: defaults)
        XCTAssertEqual(effects.inlineButtonGlass(accountId: 1), .stock)
        for style in [KyoInlineButtonGlass.system, .tinted, .stock] {
            effects.setInlineButtonGlass(style, accountId: 1)
            let restored = KyoChatEffectsPreferences(defaults: defaults)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: false, increaseContrast: false), style)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: false, reduceTransparency: false, increaseContrast: false), .stock)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: true, increaseContrast: false), .stock)
            XCTAssertEqual(restored.resolvedInlineButtonGlass(accountId: 1, allowsRestyling: true, reduceTransparency: false, increaseContrast: true), .stock)
            XCTAssertEqual(restored.inlineButtonGlass(accountId: 2), .stock)
        }
    }

    func testKyoPreviewCleanupIsOptInAndClaimsOnlyOncePerInterval() throws {
        let suite = "KyoPreviewCache.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoPreviewCachePreferences(defaults: defaults)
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

    func testKyoLocalFoldersNormalizeAndSeparateAccounts() throws {
        let suite = "KyoFolders.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = KyoLocalFolders(defaults: defaults)
        var folder = KyoLocalFolder(title: " Work\nToday ", peerIds: [9, 8, 9], requiresOwnerAuthentication: true)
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

    func testKyoAllAccountsKeepsIdenticalPeersInDistinctAccounts() {
        let a = KyoLocalFolders.accountChatKey(accountRecordId: 7, peerId: 90)
        let b = KyoLocalFolders.accountChatKey(accountRecordId: 8, peerId: 90)
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(a, KyoLocalFolders.accountChatKey(accountRecordId: 7, peerId: 90))
    }

    func testKyoSmartFolderFiltersUseOnlyExplicitSignals() {
        XCTAssertTrue(KyoSmartFolder.unreadPrivate.matches(isPrivate: true, unread: true, mentioned: false, lastWasIncoming: false))
        XCTAssertFalse(KyoSmartFolder.unreadPrivate.matches(isPrivate: false, unread: true, mentioned: true, lastWasIncoming: true))
        XCTAssertTrue(KyoSmartFolder.mentions.matches(isPrivate: false, unread: false, mentioned: true, lastWasIncoming: false))
        XCTAssertTrue(KyoSmartFolder.awaitingReply.matches(isPrivate: true, unread: false, mentioned: false, lastWasIncoming: true))
        XCTAssertFalse(KyoSmartFolder.awaitingReply.matches(isPrivate: true, unread: true, mentioned: false, lastWasIncoming: false))
    }

    func testKyoPresentationPreferencesPreserveStockDefaults() throws {
        let suite = "KyoPresentation.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoSettings(defaults: defaults)
        XCTAssertFalse(preferences.classicSettingsAppearance)
        XCTAssertTrue(preferences.showStoryRepostAction)
        preferences.classicSettingsAppearance = true
        preferences.showStoryRepostAction = false
        XCTAssertTrue(KyoSettings(defaults: defaults).classicSettingsAppearance)
        XCTAssertFalse(KyoSettings(defaults: defaults).showStoryRepostAction)
    }

    func testKyoLocalRoutesAreAnAllowlistWithoutNavigationParameters() {
        XCTAssertNil(KyoLocalRoute(url: "https://settings"))
        XCTAssertEqual(KyoLocalRoute.scheme, "kyogram")
        for scheme in [KyoLocalRoute.scheme] {
            XCTAssertEqual(KyoLocalRoute(url: "\(scheme)://settings"), .settings)
            XCTAssertEqual(KyoLocalRoute(url: "\(scheme)://history"), .history)
            XCTAssertEqual(KyoLocalRoute(url: "\(scheme.uppercased())://PROFILE/"), .profile)
            XCTAssertEqual(KyoLocalRoute(url: "\(scheme)://chat-list"), .chatList)
            XCTAssertEqual(KyoLocalRoute(url: "\(scheme)://power"), .power)
            for path in ["unknown", "history?account=2", "settings?account=2", "settings#profile",
                         "user@settings", "settings:443", "%73ettings", "settings/child", "/settings"] {
                XCTAssertNil(KyoLocalRoute(url: "\(scheme)://\(path)"), path)
            }
        }
    }

    func testKyoBotNoticesAreOptInAndIsolateAccountAndBot() throws {
        let suite = "KyoBotNotice.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoBotNoticePreferences(defaults: defaults)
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

    func testKyoRenderBudgetPreservesElapsedTimeAndLowerClientRequests() {
        XCTAssertEqual(KyoPowerPreferences.boundedDisplayFPS(screen: 120, requested: 24, cap: 60), 24)
        XCTAssertEqual(KyoPowerPreferences.boundedDisplayFPS(screen: 120, requested: 60, cap: 30), 30)
        XCTAssertEqual(KyoPowerPreferences.callbackDuration(requested: 1.0 / 60.0, elapsed: 1.0 / 30.0, constrained: true), 1.0 / 30.0)
        XCTAssertEqual(KyoPowerPreferences.callbackDuration(requested: 1.0 / 60.0, elapsed: 1.0 / 30.0, constrained: false), 1.0 / 60.0)
    }

    func testKyoPowerBudgetsOnlyReduceOptionalWork() throws {
        let suite = "KyoPowerTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoPowerPreferences(defaults: defaults)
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

    func testKyoProfileDecorationsRequireExistingContentAndRespectAccessibility() throws {
        let suite = "KyoProfileDecoration.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = KyoProfilePreferences(defaults: defaults)
        for option in KyoProfileDecoration.allCases {
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
            profile.setDecoration(option, enabled: true, accountRecordId: 1)
            XCTAssertTrue(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: false, reduceTransparency: false, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: true, increaseContrast: false))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 1, hasExistingContent: true, reduceTransparency: false, increaseContrast: true))
            XCTAssertFalse(profile.usesDecoration(option, accountRecordId: 2, hasExistingContent: true, reduceTransparency: false, increaseContrast: false))
        }
    }

    func testKyoProfileBubblesRequireVisibleOwnActiveAndUnlockedProfile() throws {
        let suite = "KyoOwnProfileBubbles.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = KyoProfilePreferences(defaults: defaults)
        func plays(_ id: Int64 = 10, ownVisible: Bool = true, unlockedActivePrimary: Bool = true, accessibility: Bool = false, power: Bool = false) -> Bool {
            return profile.ownProfileBubbleMode(accountRecordId: id, ownVisibleProfile: ownVisible, primaryActiveAndUnlocked: unlockedActivePrimary, allowsTransparency: true, prefersStill: accessibility || power) == .animated
        }
        XCTAssertFalse(plays())
        profile.setDecoration(.floatingBubbles, enabled: true, accountRecordId: 10)
        XCTAssertTrue(plays())
        XCTAssertFalse(plays(11))
        XCTAssertFalse(plays(ownVisible: false))
        XCTAssertFalse(plays(unlockedActivePrimary: false))
        XCTAssertFalse(plays(accessibility: true))
        XCTAssertFalse(plays(power: true))
        XCTAssertTrue(KyoProfilePreferences.floatingBubbleLayout(size: .zero).isEmpty)
        XCTAssertTrue(KyoProfilePreferences.floatingBubbleLayout(size: CGSize(width: CGFloat.infinity, height: 100.0)).isEmpty)
        let bounds = CGRect(x: 0.0, y: 0.0, width: 150.0, height: 62.0)
        let bubbles = KyoProfilePreferences.floatingBubbleLayout(size: bounds.size)
        XCTAssertEqual(bubbles.count, 4)
        for bubble in bubbles {
            XCTAssertTrue(bounds.contains(bubble.insetBy(dx: 0.0, dy: -7.0)))
        }
    }

    func testKyoProfileBubbleRegionStaysInAvatarBand() {
        let band = CGRect(x: 12.0, y: 0.0, width: 364.0, height: 0.0)
        let avatar = CGRect(x: 144.0, y: 78.0, width: 100.0, height: 100.0)
        XCTAssertEqual(
            KyoProfilePreferences.floatingBubbleRegion(horizontalBand: band, avatarFrame: avatar, navigationBottom: 92.0),
            CGRect(x: 12.0, y: 94.0, width: 364.0, height: 84.0)
        )
        XCTAssertNil(KyoProfilePreferences.floatingBubbleRegion(horizontalBand: band, avatarFrame: avatar, navigationBottom: 155.0))
        XCTAssertNil(KyoProfilePreferences.floatingBubbleRegion(horizontalBand: CGRect(x: 0.0, y: 0.0, width: 100.0, height: 0.0), avatarFrame: avatar, navigationBottom: 92.0))
    }

    func testKyoProfileBubbleHostBlocksBeforeUIKitStateUpdatesAndRecovers() {
        var host = KyoProfileBubbleHostActivity()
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

    func testKyoAvatarRingUsesAnInnerAccentIndependentlyOfStories() throws {
        let suite = "KyoProfileRing.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = KyoProfilePreferences(defaults: defaults)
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

    func testKyoProfileSplitIdentifiersPreserveOlderChoicesIndependently() throws {
        let suite = "KyoProfileMetadata.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = KyoProfilePreferences(defaults: defaults)
        XCTAssertFalse(profile[.peerId])
        XCTAssertFalse(profile[.photoDataCenter])
        defaults.set(true, forKey: "KyoGram.profile.identifiers")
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

    func testKyoProfileIdentifiersOnlyShowSelectedExistingValues() throws {
        let suite = "KyoProfileIdentifierRows.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = KyoProfilePreferences(defaults: defaults)
        func rows(photoDC: Int? = 4, secret: Bool = false) -> [KyoProfilePreferences.Identifier] {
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

    func testKyoProfileCompactBubbleBandLeavesRoomForMotion() {
        for height: CGFloat in [34.0, 40.0, 55.0, 62.0, 89.0] {
            let band = CGRect(x: 0, y: 0, width: 240, height: height)
            let bubbles = KyoProfilePreferences.floatingBubbleLayout(size: band.size)
            XCTAssertEqual(bubbles.count, 4)
            XCTAssertTrue(bubbles.allSatisfy { band.contains($0.insetBy(dx: 0, dy: -7.0)) })
        }
        XCTAssertTrue(KyoProfilePreferences.floatingBubbleLayout(size: CGSize(width: 240, height: 25)).isEmpty)
    }

    func testKyoBlankStoredProfileAliasesUseNativeHeaderWithoutRewritingDefaults() throws {
        let suite = "KyoProfileAliasLegacy.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoProfilePreferences(defaults: defaults)
        let key = "KyoGram.profile.localAlias.101"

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

    func testKyoLocalAliasKeepsMeaningfulWhitespaceAndEmojiScalars() throws {
        let suite = "KyoProfileAliasUnicode.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoProfilePreferences(defaults: defaults)
        let key = "KyoGram.profile.localAlias.101"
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

    func testKyoProfileAliasIsLocalAndAccountScoped() throws {
        let suite = "KyoProfileTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoProfilePreferences(defaults: defaults)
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

    func testKyoTelegramRegistrationMonthValidation() {
        let month = KyoProfilePreferences.registrationMonth("12.2022")
        XCTAssertEqual(month?.monthIndex, 11)
        XCTAssertEqual(month?.yearSince1900, 122)
        XCTAssertNil(KyoProfilePreferences.registrationMonth(nil))
        XCTAssertNil(KyoProfilePreferences.registrationMonth("0.2022"))
        XCTAssertNil(KyoProfilePreferences.registrationMonth("13.2022"))
        XCTAssertNil(KyoProfilePreferences.registrationMonth("12.-2147483648"))
    }

    func testKyoReadingChatRowsRequireRoomAndRespectNativeTextMeasurements() throws {
        let suite = "KyoChatListReadingRows.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoChatListPreferences(defaults: defaults)
        XCTAssertFalse(preferences.appearance.readingRows)
        preferences[.readingRows] = true
        XCTAssertTrue(KyoChatListPreferences(defaults: defaults).appearance.readingRows)
        XCTAssertFalse(preferences.appearance.compactRows)
        XCTAssertFalse(preferences.appearance.compactPreview)

        // A three-line cap is not three reserved lines, and the one-line setting wins.
        XCTAssertEqual(KyoChatListRowSizing.previewLines(singleLine: false, expanded: preferences.appearance.readingRows, nativeAllowsSecondLine: false), 3)
        preferences[.compactPreview] = true
        XCTAssertEqual(KyoChatListRowSizing.previewLines(singleLine: preferences.appearance.compactPreview, expanded: preferences.appearance.readingRows, nativeAllowsSecondLine: true), 1)
        XCTAssertTrue(preferences.appearance.readingRows)
    }

    func testChatRowSwipePolicyRoundTrip() throws {
        let suite = "KyoGram.ChatRowSwipe.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoChatListPreferences(defaults: defaults)
        func policy() -> KyoChatListSwipePolicy {
            return KyoChatListPreferences(defaults: defaults).appearance.swipePolicy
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

    func testKyoChatRowPreviewLimitsAndAuthorFormatting() {
        for allowsSecond in [false, true] {
            XCTAssertEqual(KyoChatListRowSizing.previewLines(singleLine: true, expanded: true, nativeAllowsSecondLine: allowsSecond), 1)
            XCTAssertEqual(KyoChatListRowSizing.previewLines(singleLine: true, expanded: false, nativeAllowsSecondLine: allowsSecond), 1)
            XCTAssertEqual(KyoChatListRowSizing.previewLines(singleLine: false, expanded: true, nativeAllowsSecondLine: allowsSecond), 3)
            XCTAssertEqual(KyoChatListRowSizing.previewLines(singleLine: false, expanded: false, nativeAllowsSecondLine: allowsSecond), allowsSecond ? 2 : 1)
        }
        let role = NSAttributedString.Key("role")
        let author = NSAttributedString(string: "Sender", attributes: [role: "author"])
        let preview = NSAttributedString(string: "message", attributes: [role: "spoiler"])
        let result = KyoChatListRowSizing.inlinePreview(author: author, preview: preview)
        XCTAssertEqual(result.string, "Sender: message")
        XCTAssertEqual(result.attribute(role, at: 6, effectiveRange: nil) as? String, "author")
        XCTAssertEqual(result.attribute(role, at: 8, effectiveRange: nil) as? String, "spoiler")
        XCTAssertEqual(KyoChatListRowSizing.inlinePreview(author: author, preview: nil).string, "Sender")
        XCTAssertEqual(KyoChatListRowSizing.inlinePreview(author: NSAttributedString(string: ""), preview: preview).string, "message")
    }

    func testKyoChatRowFitsActualTextHeadingAndTrailingAccessoriesWithoutDateFooter() {
        let fit = KyoChatListRowSizing.adaptiveBody
        // Measured text, not the selected maximum: a single-line reply only needs the avatar height.
        let short = fit(43, 26, 60, 6, 0, 0)
        XCTAssertEqual(short.height, 72)
        XCTAssertNil(short.badgeBottom)
        XCTAssertEqual(fit(43, 26, 47, 4, 0, 0).height, 55)
        XCTAssertEqual(fit(83, 26, 60, 6, 0, 0).height, 89)
        // The native date stays in the heading, even when its height exceeds that of the title.
        XCTAssertEqual(fit(43, 90, 47, 4, 0, 0).height, 94)
        // Larger fonts, trailing badges, and visible actions extend the row only as needed.
        XCTAssertEqual(fit(139, 26, 60, 9, 0, 0).height, 148)
        let badge = fit(43, 54, 47, 4, 22, 0)
        XCTAssertEqual(badge.badgeBottom, 78)
        XCTAssertEqual(badge.height, 82)
        XCTAssertEqual(fit(43, 26, 47, 4, 0, 78).height, 82)
        XCTAssertEqual(fit(20, 26, 25, 4, 0, 0).height, 44)
    }

    func testKyoChatListPreferencesPersistAndScopeRememberedFolderByAccount() throws {
        let suite = "KyoChatListTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoChatListPreferences(defaults: defaults)
        XCTAssertFalse(preferences[.hideAllChatsTab])
        XCTAssertFalse(preferences.appearance.compactRows)
        preferences[.compactRows] = true
        preferences[.rememberFolder] = true
        preferences.rememberSelection(42, accountId: 1)
        XCTAssertTrue(KyoChatListPreferences(defaults: defaults).appearance.compactRows)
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

    func testKyoChatListUsesAvailableFolderAndTruncatesByGrapheme() {
        XCTAssertEqual(KyoChatListPreferences.startingSelection(saved: 42, available: [3, 42]), 42)
        XCTAssertEqual(KyoChatListPreferences.startingSelection(saved: 99, available: [3, 42]), 3)
        XCTAssertEqual(KyoChatListPreferences.startingSelection(saved: 99, available: []), KyoChatListPreferences.allChatsId)
        XCTAssertEqual(KyoChatListPreferences.compactTitle("👩🏿‍🚀🚂x", maxCharacters: 2), "👩🏿‍🚀…")
        XCTAssertEqual(KyoChatListPreferences.compactTitle("Work"), "Work")
    }

    func testStorageModeRequestPersistsAndCanBeCleared() throws {
        let suite = "KyoStorageModeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoSettings(defaults: defaults)
        XCTAssertNil(settings.storageModeRequest)
        settings.storageModeRequest = .shared
        XCTAssertEqual(KyoSettings(defaults: defaults).storageModeRequest, .shared)
        settings.storageModeRequest = nil
        XCTAssertNil(KyoSettings(defaults: defaults).storageModeRequest)
    }

    func testPasscodeMigrationCopiesAndRollsBackOnlyNewItems() throws {
        let credential = Data("{\"version\":1,\"id\":\"test\"}".utf8)
        let source = ["credential": credential, "device": Data("device".utf8)]
        var target: [String: Data] = ["device": Data("device".utf8)]
        let rollback = try kyoCopyPasscodeItems(readSource: { source[$0] }, readDestination: { target[$0] }, writeDestination: { target[$0] = $1 }, deleteDestination: { target.removeValue(forKey: $0) })
        XCTAssertEqual(target["credential"], credential)
        rollback()
        XCTAssertNil(target["credential"])
        XCTAssertEqual(target["device"], source["device"])
    }

    func testPasscodeMigrationRefusesConflictsAndBiometrics() throws {
        let credential = Data("{\"version\":1,\"id\":\"test\"}".utf8)
        let biometric = Data("{\"version\":1,\"id\":\"test\",\"biometricAccount\":\"biometric.test\"}".utf8)
        var writes = 0
        XCTAssertThrowsError(try kyoCopyPasscodeItems(readSource: { $0 == "credential" ? credential : nil }, readDestination: { $0 == "credential" ? Data("other".utf8) : nil }, writeDestination: { _, _ in writes += 1 }, deleteDestination: { _ in })) { error in
            XCTAssertEqual(error as? KyoPasscodeMigrationError, .destinationConflict)
        }
        XCTAssertThrowsError(try kyoCopyPasscodeItems(readSource: { $0 == "credential" ? biometric : nil }, readDestination: { _ in nil }, writeDestination: { _, _ in writes += 1 }, deleteDestination: { _ in })) { error in
            XCTAssertEqual(error as? KyoPasscodeMigrationError, .biometricMigrationUnavailable)
        }
        XCTAssertEqual(writes, 0)
    }
    func testExtendedBackgroundDefaultsOffAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoSettings(defaults: defaults)
        XCTAssertFalse(settings.extendedBackgroundNotifications)
        settings.extendedBackgroundNotifications = true
        XCTAssertTrue(KyoSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))).extendedBackgroundNotifications)
    }
    func testBackgroundNotificationsDefaultOffAndPersist() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoSettings(defaults: defaults)
        XCTAssertFalse(settings.backgroundNotifications)
        settings.backgroundNotifications = true
        XCTAssertTrue(KyoSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))).backgroundNotifications)
        settings.backgroundNotifications = false
        XCTAssertFalse(settings.backgroundNotifications)
    }

    func testRecentOnlineObservationRejectsStaleAndFutureActivity() {
        XCTAssertTrue(KyoSettings.isRecentOnlineObservation(activityTimestamp: 1_000, now: 1_000))
        XCTAssertTrue(KyoSettings.isRecentOnlineObservation(activityTimestamp: 970, now: 1_000))
        XCTAssertFalse(KyoSettings.isRecentOnlineObservation(activityTimestamp: 969, now: 1_000))
        XCTAssertFalse(KyoSettings.isRecentOnlineObservation(activityTimestamp: 1_001, now: 1_000))
        XCTAssertFalse(KyoSettings.isRecentOnlineObservation(activityTimestamp: .min, now: .max))
    }

    func testObservedEventSettingsAreAccountScopedAndRetainLegacyChoice() throws {
        let suite = "KyoSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoSettings(defaults: defaults)
        XCTAssertTrue(settings.saveObservedActivity(accountId: 1))
        XCTAssertTrue(settings.saveReadDates(accountId: 2))
        settings.saveObservedActivity = false
        settings.saveReadDates = false
        XCTAssertFalse(settings.saveObservedActivity(accountId: 1))
        XCTAssertFalse(settings.saveReadDates(accountId: 2))
        settings.setSaveObservedActivity(true, accountId: 1)
        settings.setSaveReadDates(true, accountId: 2)
        let restored = KyoSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertTrue(restored.saveObservedActivity(accountId: 1))
        XCTAssertFalse(restored.saveObservedActivity(accountId: 2))
        XCTAssertFalse(restored.saveReadDates(accountId: 1))
        XCTAssertTrue(restored.saveReadDates(accountId: 2))
    }

    func testObservedActivityAndReadDatesDefaultOnAndPersistExplicitChoices() throws {
        let suite = "KyoSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoSettings(defaults: defaults)
        XCTAssertTrue(settings.saveObservedActivity)
        XCTAssertTrue(settings.saveReadDates)
        settings.saveObservedActivity = false
        settings.saveReadDates = false
        let restored = KyoSettings(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertFalse(restored.saveObservedActivity)
        XCTAssertFalse(restored.saveReadDates)
    }

    func testStoryCameraSwipeDefaultsEnabledAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoSettings(defaults: defaults)
        XCTAssertFalse(settings.disableStorySwipe)
        settings.disableStorySwipe = true
        XCTAssertTrue(KyoSettings(defaults: defaults).disableStorySwipe)
        settings.disableStorySwipe = false
        XCTAssertFalse(settings.disableStorySwipe)
    }

    func testTranslationProviderDefaultsToTelegramAndPersists() throws {
        let suite = "KyoGram.Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = KyoSettings(defaults: defaults)
        XCTAssertEqual(settings.translationProvider, .telegram)
        for provider in [KyoTranslationProvider.google, .system, .telegram] {
            settings.translationProvider = provider
            XCTAssertEqual(KyoSettings(defaults: defaults).translationProvider, provider)
        }
    }
}
