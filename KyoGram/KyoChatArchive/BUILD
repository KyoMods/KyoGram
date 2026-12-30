load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "KyoChatArchive",
    module_name = "KyoChatArchive",
    srcs = ["KyoChatArchive.swift", "KyoExportTemporaryFile.swift"],
    visibility = [
        "//KyoGram/KyoSettingsUI:__pkg__",
        "//KyoGram/Tests:__pkg__",
        "//submodules/TelegramUI:__pkg__",
    ],
)
