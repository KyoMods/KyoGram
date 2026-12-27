load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple/testing/default_runner:ios_test_runner.bzl", "ios_test_runner")

swift_test(
    name = "AstroSettingsTests",
    srcs = ["AstroSettingsTests.swift", "AstroStorageIntegrationTests.swift", "AstroRootDockTests.swift", "AstroPreferenceUpgradeTests.swift", "AstroChatListFolderPolicyTests.swift", "AstroChatOptionsTests.swift", "AstroLocalMessageHistoryTests.swift", "AstroContactNotesTests.swift", "AstroReplyReminderTests.swift", "AstroChatExcerptTests.swift", "AstroDeviceChatPinsTests.swift", "AstroSearchWeekTests.swift", "AstroChatTextScaleTests.swift", "AstroChatFavoriteReactionsTests.swift", "AstroTouchSoundsTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

swift_test(
    name = "AstroAtomicStateTests",
    srcs = [
        "AstroAtomicStateTests.swift",
        "//submodules/TelegramCore:Sources/AccountManager/AstroAtomicStateInitialization.swift",
    ],
)

swift_test(
    name = "AstroNotificationPrivacyTests",
    srcs = [
        "AstroNotificationPrivacyTests.swift",
        "//submodules/TelegramUI:Sources/AstroNotificationPrivacy.swift",
    ],
)

swift_test(
    name = "AstroPrivacySettingsTests",
    srcs = ["AstroPrivacySettingsTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

swift_test(
    name = "AstroChatArchiveTests",
    srcs = ["AstroChatArchiveTests.swift", "AstroArchiveTemporaryStoreTests.swift"],
    deps = ["//KyoGram/AstroChatArchive"],
)

swift_test(
    name = "AstroAppearancePresetTests",
    srcs = ["AstroAppearancePresetTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

swift_test(
    name = "AstroLocalSendDaysTests",
    srcs = ["AstroLocalSendDaysTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

swift_library(
    name = "AstroPhotoCompressionTestsLib",
    testonly = True,
    srcs = ["AstroPhotoCompressionTests.swift"],
    deps = ["//submodules/ImageCompression:ImageCompression"],
)

ios_test_runner(
    name = "AstroPhotoCompressionTestRunner",
    device_type = "iPhone 17",
    os_version = "27.0",  # iPhone 17 runtime on the xcode-27 runner.
)

swift_library(
    name = "KyoMediaPreflightTestsLib",
    testonly = True,
    srcs = ["KyoMediaPreflightTests.swift"],
    deps = [
        "//KyoGram/AstroSettings",
        "//submodules/Media/LocalAudioTranscription",
        "//submodules/SSignalKit/SwiftSignalKit",
    ],
)

ios_unit_test(
    name = "KyoMediaPreflightTests",
    minimum_os_version = "15.0",
    runner = ":AstroPhotoCompressionTestRunner",
    deps = [":KyoMediaPreflightTestsLib"],
)

ios_unit_test(
    name = "AstroPhotoCompressionTests",
    minimum_os_version = "15.0",
    runner = ":AstroPhotoCompressionTestRunner",
    deps = [":AstroPhotoCompressionTestsLib"],
)

swift_test(
    name = "AstroSettingsDiscoveryTests",
    srcs = [
        "AstroSettingsDiscoveryTests.swift",
        "AstroSettingsLandingVisualsTests.swift",
        "//KyoGram/AstroSettingsUI:AstroSettingsLandingVisuals.swift",
        "AstroOrbitGeometryTests.swift",
        "//KyoGram/AstroSettingsUI:AstroOrbitGeometry.swift",
        "//KyoGram/AstroSettingsUI:AstroSettingsDiscovery.swift",
        "//KyoGram/AstroSettingsUI:AstroSettingsIndex.swift",
        "//KyoGram/AstroSettingsUI:AstroSettingsLabels.swift",
    ],
    deps = ["//KyoGram/AstroSettings", "//submodules/MergeLists"],
)

swift_test(
    name = "AstroAppIconSelectionTests",
    srcs = ["AstroAppIconSelectionTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

swift_test(
    name = "AstroAppearanceProfilesTests",
    srcs = ["AstroAppearanceProfilesTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

swift_test(
    name = "AstroProfileEmojiStatusGlassTests",
    srcs = ["AstroProfileEmojiStatusGlassTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

swift_test(
    name = "AstroProfileCardLayoutTests",
    srcs = ["AstroProfileCardLayoutTests.swift", "AstroProfilePhotoRingTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)


swift_test(
    name = "AstroFolderRowTests",
    srcs = [
        "AstroFolderRowTests.swift",
        "//KyoGram/AstroSettingsUI:AstroFolderRow.swift",
    ],
    deps = ["//submodules/MergeLists"],
)

# TelegramPresentationData links UIKit, so this test runs in the iOS simulator
# rather than as a host macOS swift_test.
swift_library(
    name = "AstroDetailedThemeTestsLib",
    testonly = True,
    srcs = [
        "AstroDetailedThemeTests.swift",
        "AstroPersistentPreferenceKeysTests.swift",
        "AstroDetailedThemeRendererTests.swift",
        "//submodules/TelegramUI:Sources/AstroAppearancePresentation.swift",
        "//submodules/TelegramUI:Sources/AstroDetailedThemePresentation.swift",
    ],
    deps = [
        "//KyoGram/AstroSettings",
        "//submodules/Display",
        "//submodules/SSignalKit/SwiftSignalKit",
        "//submodules/TelegramCore",
        "//submodules/TelegramPresentationData",
        "//submodules/TelegramUIPreferences",
    ],
)

ios_unit_test(
    name = "AstroDetailedThemeTests",
    minimum_os_version = "15.0",
    runner = ":AstroPhotoCompressionTestRunner",
    # defaultPresentationData reads the production English strings and generated index
    # from the application bundle, not from the injected XCTest bundle.
    test_host = "//Tests/ComposerHarness:ComposerHarness",
    deps = [":AstroDetailedThemeTestsLib"],
)

swift_test(
    name = "AstroLocalizationTests",
    srcs = [
        "AstroLocalizationTests.swift",
        "//submodules/TelegramPresentationData:Sources/AstroLocalizationResolver.swift",
    ],
)

swift_test(
    name = "AstroWallpaperEffectLayoutTests",
    srcs = ["AstroWallpaperEffectLayoutTests.swift"],
    deps = ["//KyoGram/AstroSettings"],
)

# Compile the production ornament renderer, not a reconstruction of its paths.
swift_library(
    name = "KyoWinterRenderingTestsLib",
    testonly = True,
    srcs = [
        "KyoWinterRenderingTests.swift",
        "//submodules/TelegramUI:Sources/AstroWinterWallpaper.swift",
    ],
    deps = ["//KyoGram/AstroSettings", "//submodules/Display"],
)

ios_unit_test(
    name = "KyoWinterRenderingTests",
    minimum_os_version = "15.0",
    runner = ":AstroPhotoCompressionTestRunner",
    deps = [":KyoWinterRenderingTestsLib"],
)

# Real profile-card material, layout/hit testing, and opt-in behavior on iPhone.
swift_library(
    name = "KyoProfileVisualTestsLib",
    testonly = True,
    srcs = [
        "KyoProfileVisualTests.swift",
        "AstroProfileCardLayoutTests.swift",
        "AstroProfilePhotoRingTests.swift",
        "AstroProfileEmojiStatusGlassTests.swift",
    ],
    deps = ["//KyoGram/AstroSettings"],
)

ios_unit_test(
    name = "KyoProfileVisualTests",
    minimum_os_version = "15.0",
    runner = ":AstroPhotoCompressionTestRunner",
    deps = [":KyoProfileVisualTestsLib"],
)

# App's real search field, on an iOS simulator without a Telegram session.
swift_library(
    name = "KyoSettingsSearchFieldUITestsLib",
    testonly = True,
    srcs = [
        "KyoSettingsSearchFieldUITests.swift",
        "//KyoGram/AstroSettingsUI:AstroSettingsLandingVisuals.swift",
        "//KyoGram/AstroSettingsUI:AstroSettingsSearchField.swift",
    ],
)

ios_unit_test(
    name = "KyoSettingsSearchFieldUITests",
    minimum_os_version = "15.0",
    runner = ":AstroPhotoCompressionTestRunner",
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
    runner = ":AstroPhotoCompressionTestRunner",
    deps = [":KyoVoiceConversionTestsLib"],
)
