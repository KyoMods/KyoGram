load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple/testing/default_runner:ios_test_runner.bzl", "ios_test_runner")

swift_test(
    name = "KyoSettingsTests",
    srcs = ["KyoSettingsTests.swift", "KyoStorageIntegrationTests.swift", "KyoRootDockTests.swift", "KyoPreferenceUpgradeTests.swift", "KyoChatListFolderPolicyTests.swift", "KyoChatOptionsTests.swift", "KyoLocalMessageHistoryTests.swift", "KyoContactNotesTests.swift", "KyoReplyReminderTests.swift", "KyoChatExcerptTests.swift", "KyoDeviceChatPinsTests.swift", "KyoSearchWeekTests.swift", "KyoChatTextScaleTests.swift", "KyoChatFavoriteReactionsTests.swift", "KyoTouchSoundsTests.swift", "KyoAutoReplyTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

swift_test(
    name = "KyoAtomicStateTests",
    srcs = [
        "KyoAtomicStateTests.swift",
        "//submodules/TelegramCore:Sources/AccountManager/KyoAtomicStateInitialization.swift",
    ],
)

swift_test(
    name = "KyoNotificationPrivacyTests",
    srcs = [
        "KyoNotificationPrivacyTests.swift",
        "//submodules/TelegramUI:Sources/KyoNotificationPrivacy.swift",
    ],
)

swift_test(
    name = "KyoLyricsTests",
    srcs = [
        "KyoLyricsTests.swift",
        "//submodules/TelegramUI:Sources/KyoLyricsCore.swift",
    ],
)

swift_test(
    name = "KyoPrivacySettingsTests",
    srcs = ["KyoPrivacySettingsTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

swift_test(
    name = "KyoChatArchiveTests",
    srcs = ["KyoChatArchiveTests.swift", "KyoArchiveTemporaryStoreTests.swift"],
    deps = ["//KyoGram/KyoChatArchive"],
)

swift_test(
    name = "KyoAppearancePresetTests",
    srcs = ["KyoAppearancePresetTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

swift_test(
    name = "KyoLocalSendDaysTests",
    srcs = ["KyoLocalSendDaysTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

swift_library(
    name = "KyoPhotoCompressionTestsLib",
    testonly = True,
    srcs = ["KyoPhotoCompressionTests.swift"],
    deps = ["//submodules/ImageCompression:ImageCompression"],
)

ios_test_runner(
    name = "KyoPhotoCompressionTestRunner",
    device_type = "iPhone 17",
    os_version = "27.0",  # iPhone 17 runtime on the xcode-27 runner.
)

swift_library(
    name = "KyoMediaPreflightTestsLib",
    testonly = True,
    srcs = ["KyoMediaPreflightTests.swift"],
    deps = [
        "//KyoGram/KyoSettings",
        "//submodules/Media/LocalAudioTranscription",
        "//submodules/SSignalKit/SwiftSignalKit",
    ],
)

ios_unit_test(
    name = "KyoMediaPreflightTests",
    minimum_os_version = "15.0",
    runner = ":KyoPhotoCompressionTestRunner",
    deps = [":KyoMediaPreflightTestsLib"],
)

ios_unit_test(
    name = "KyoPhotoCompressionTests",
    minimum_os_version = "15.0",
    runner = ":KyoPhotoCompressionTestRunner",
    deps = [":KyoPhotoCompressionTestsLib"],
)

swift_test(
    name = "KyoSettingsDiscoveryTests",
    srcs = [
        "KyoSettingsDiscoveryTests.swift",
        "KyoSettingsLandingVisualsTests.swift",
        "//KyoGram/KyoSettingsUI:KyoSettingsLandingVisuals.swift",
        "KyoOrbitGeometryTests.swift",
        "//KyoGram/KyoSettingsUI:KyoOrbitGeometry.swift",
        "//KyoGram/KyoSettingsUI:KyoSettingsDiscovery.swift",
        "//KyoGram/KyoSettingsUI:KyoSettingsIndex.swift",
        "//KyoGram/KyoSettingsUI:KyoSettingsLabels.swift",
    ],
    deps = ["//KyoGram/KyoSettings", "//submodules/MergeLists"],
)

swift_test(
    name = "KyoAppIconSelectionTests",
    srcs = ["KyoAppIconSelectionTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

swift_test(
    name = "KyoAppearanceProfilesTests",
    srcs = ["KyoAppearanceProfilesTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

swift_test(
    name = "KyoProfileEmojiStatusGlassTests",
    srcs = ["KyoProfileEmojiStatusGlassTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

swift_test(
    name = "KyoProfileCardLayoutTests",
    srcs = ["KyoProfileCardLayoutTests.swift", "KyoProfilePhotoRingTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)


swift_test(
    name = "KyoFolderRowTests",
    srcs = [
        "KyoFolderRowTests.swift",
        "//KyoGram/KyoSettingsUI:KyoFolderRow.swift",
    ],
    deps = ["//submodules/MergeLists"],
)

# TelegramPresentationData links UIKit, so this test runs in the iOS simulator
# rather than as a host macOS swift_test.
swift_library(
    name = "KyoDetailedThemeTestsLib",
    testonly = True,
    srcs = [
        "KyoDetailedThemeTests.swift",
        "KyoPersistentPreferenceKeysTests.swift",
        "KyoDetailedThemeRendererTests.swift",
        "//submodules/TelegramUI:Sources/KyoAppearancePresentation.swift",
        "//submodules/TelegramUI:Sources/KyoDetailedThemePresentation.swift",
    ],
    deps = [
        "//KyoGram/KyoSettings",
        "//submodules/Display",
        "//submodules/SSignalKit/SwiftSignalKit",
        "//submodules/TelegramCore",
        "//submodules/TelegramPresentationData",
        "//submodules/TelegramUIPreferences",
    ],
)

ios_unit_test(
    name = "KyoDetailedThemeTests",
    minimum_os_version = "15.0",
    runner = ":KyoPhotoCompressionTestRunner",
    # defaultPresentationData reads the production English strings and generated index
    # from the application bundle, not from the injected XCTest bundle.
    test_host = "//Tests/ComposerHarness:ComposerHarness",
    deps = [":KyoDetailedThemeTestsLib"],
)

swift_test(
    name = "KyoLocalizationTests",
    srcs = [
        "KyoLocalizationTests.swift",
        "//submodules/TelegramPresentationData:Sources/KyoLocalizationResolver.swift",
    ],
)

swift_test(
    name = "KyoWallpaperEffectLayoutTests",
    srcs = ["KyoWallpaperEffectLayoutTests.swift"],
    deps = ["//KyoGram/KyoSettings"],
)

# Compile the production ornament renderer, not a reconstruction of its paths.
swift_library(
    name = "KyoWinterRenderingTestsLib",
    testonly = True,
    srcs = [
        "KyoWinterRenderingTests.swift",
        "//submodules/TelegramUI:Sources/KyoWinterWallpaper.swift",
    ],
    deps = ["//KyoGram/KyoSettings", "//submodules/Display"],
)

ios_unit_test(
    name = "KyoWinterRenderingTests",
    minimum_os_version = "15.0",
    runner = ":KyoPhotoCompressionTestRunner",
    deps = [":KyoWinterRenderingTestsLib"],
)

# Real profile-card material, layout/hit testing, and opt-in behavior on iPhone.
swift_library(
    name = "KyoProfileVisualTestsLib",
    testonly = True,
    srcs = [
        "KyoProfileVisualTests.swift",
        "KyoProfileCardLayoutTests.swift",
        "KyoProfilePhotoRingTests.swift",
        "KyoProfileEmojiStatusGlassTests.swift",
    ],
    deps = ["//KyoGram/KyoSettings"],
)

ios_unit_test(
    name = "KyoProfileVisualTests",
    minimum_os_version = "15.0",
    runner = ":KyoPhotoCompressionTestRunner",
    deps = [":KyoProfileVisualTestsLib"],
)

# App's real search field, on an iOS simulator without a Telegram session.
swift_library(
    name = "KyoSettingsSearchFieldUITestsLib",
    testonly = True,
    srcs = [
        "KyoSettingsSearchFieldUITests.swift",
        "//KyoGram/KyoSettingsUI:KyoSettingsLandingVisuals.swift",
        "//KyoGram/KyoSettingsUI:KyoSettingsSearchField.swift",
    ],
)

ios_unit_test(
    name = "KyoSettingsSearchFieldUITests",
    minimum_os_version = "15.0",
    runner = ":KyoPhotoCompressionTestRunner",
    # Becoming first responder needs UIApplicationMain and a foreground UIWindowScene.
    test_host = "//Tests/ComposerHarness:ComposerHarness",
    deps = [":KyoSettingsSearchFieldUITestsLib"],
)

swift_library(
    name = "KyoVoiceConversionTestsLib",
    testonly = True,
    srcs = ["KyoVoiceConversionTests.swift"],
    deps = [
        "//submodules/Media/ConvertOpusToAAC",
        "//submodules/SSignalKit/SwiftSignalKit",
    ],
)

ios_unit_test(
    name = "KyoVoiceConversionTests",
    minimum_os_version = "15.0",
    runner = ":KyoPhotoCompressionTestRunner",
    deps = [":KyoVoiceConversionTestsLib"],
)
