load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple/testing/default_runner:ios_test_runner.bzl", "ios_test_runner")

swift_library(
    name = "ChatMessageActionButtonsNode",
    module_name = "ChatMessageActionButtonsNode",
    srcs = glob([
        "Sources/**/*.swift",
    ]),
    copts = [
        "-warnings-as-errors",
    ],
    deps = [
        "//KyoGram/AstroSettings",
        "//submodules/TelegramUI/Components/GlassBackgroundComponent",
        "//submodules/SSignalKit/SwiftSignalKit",
        "//submodules/AsyncDisplayKit",
        "//submodules/TelegramCore",
        "//submodules/Display",
        "//submodules/TelegramPresentationData",
        "//submodules/AccountContext",
        "//submodules/WallpaperBackgroundNode",
        "//submodules/UrlHandling",
        "//submodules/TelegramUI/Components/TextLoadingEffect",
        "//submodules/ComponentFlow",
        "//submodules/Components/ComponentDisplayAdapters",
        "//submodules/TelegramUI/Components/EmojiStatusComponent",
        "//submodules/TelegramUI/Components/Chat/ChatMessageItemCommon",
        "//submodules/TelegramUI/Components/StaticGlassBackground",
    ],
    visibility = [
        "//visibility:public",
    ],
)

swift_library(
    name = "InlineButtonGlassPolicyTestsLib",
    testonly = True,
    srcs = glob(["Tests/**/*.swift"]),
    deps = [
        ":ChatMessageActionButtonsNode",
        "//submodules/AsyncDisplayKit",
        "//submodules/Display",
        "//submodules/WallpaperBackgroundNode",
        "//submodules/SSignalKit/SwiftSignalKit",
        "//submodules/TelegramCore",
        "//submodules/TelegramUI/Components/TextLoadingEffect",
    ],
)

ios_test_runner(
    name = "InlineButtonGlassPolicyRunner",
    device_type = "iPhone 17",
    os_version = "26.5",
)

ios_unit_test(
    name = "InlineButtonGlassPolicyTests",
    minimum_os_version = "15.0",
    runner = ":InlineButtonGlassPolicyRunner",
    deps = [":InlineButtonGlassPolicyTestsLib"],
    visibility = ["//visibility:public"],
)
