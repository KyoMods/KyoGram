load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "AstroChatArchive",
    module_name = "AstroChatArchive",
    srcs = ["AstroChatArchive.swift", "AstroExportTemporaryFile.swift"],
    visibility = [
        "//KyoGram/AstroSettingsUI:__pkg__",
        "//KyoGram/Tests:__pkg__",
        "//submodules/TelegramUI:__pkg__",
    ],
)
