load("@build_bazel_rules_swift//swift:swift.bzl", "swift_test")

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
