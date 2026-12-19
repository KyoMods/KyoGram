load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple/testing/default_runner:ios_test_runner.bzl", "ios_test_runner")

swift_test(
    name = "AstroSettingsTests",
    srcs = ["AstroSettingsTests.swift"],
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
