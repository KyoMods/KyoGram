load("@build_bazel_rules_swift//swift:swift.bzl", "swift_test")

swift_test(
    name = "AstroSettingsTests",
    srcs = ["AstroSettingsTests.swift", "AstroChatOptionsTests.swift", "AstroLocalMessageHistoryTests.swift", "AstroContactNotesTests.swift", "AstroReplyReminderTests.swift", "AstroChatExcerptTests.swift", "AstroDeviceChatPinsTests.swift"],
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
    name = "AstroLocalSendDaysTests",
    srcs = ["AstroLocalSendDaysTests.swift"],
    deps = ["//AstroGram/AstroSettings"],
)
