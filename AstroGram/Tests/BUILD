load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple/testing/default_runner:ios_test_runner.bzl", "ios_test_runner")

swift_test(
    name = "AstroSettingsTests",
    srcs = ["AstroSettingsTests.swift", "AstroChatOptionsTests.swift", "AstroLocalMessageHistoryTests.swift", "AstroContactNotesTests.swift", "AstroReplyReminderTests.swift", "AstroChatExcerptTests.swift", "AstroDeviceChatPinsTests.swift", "AstroSearchWeekTests.swift", "AstroChatTextScaleTests.swift", "AstroChatFavoriteReactionsTests.swift", "AstroTouchSoundsTests.swift"],
    deps = ["//AstroGram/AstroSettings"],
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
    deps = ["//AstroGram/AstroSettings"],
)

swift_test(
    name = "AstroChatArchiveTests",
    srcs = ["AstroChatArchiveTests.swift", "AstroArchiveTemporaryStoreTests.swift"],
    deps = ["//AstroGram/AstroChatArchive"],
)

swift_test(
    name = "AstroAppearancePresetTests",
    srcs = ["AstroAppearancePresetTests.swift"],
    deps = ["//AstroGram/AstroSettings"],
)

swift_test(
    name = "AstroLocalSendDaysTests",
    srcs = ["AstroLocalSendDaysTests.swift"],
    deps = ["//AstroGram/AstroSettings"],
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
    os_version = "26.5",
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
        "AstroOrbitGeometryTests.swift",
        "//AstroGram/AstroSettingsUI:AstroOrbitGeometry.swift",
        "//AstroGram/AstroSettingsUI:AstroSettingsDiscovery.swift",
        "//AstroGram/AstroSettingsUI:AstroSettingsIndex.swift",
        "//AstroGram/AstroSettingsUI:AstroSettingsLabels.swift",
    ],
    deps = ["//AstroGram/AstroSettings", "//submodules/MergeLists"],
)

swift_test(
    name = "AstroAppearanceProfilesTests",
    srcs = ["AstroAppearanceProfilesTests.swift"],
    deps = ["//AstroGram/AstroSettings"],
)

swift_test(
    name = "AstroProfileCardLayoutTests",
    srcs = ["AstroProfileCardLayoutTests.swift"],
    deps = ["//AstroGram/AstroSettings"],
)
