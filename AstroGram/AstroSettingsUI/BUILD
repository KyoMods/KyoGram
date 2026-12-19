load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "AstroSettingsUI",
    module_name = "AstroSettingsUI",
    srcs = ["AstroSettingsController.swift", "AstroSettingsHeader.swift", "AstroLocalHistoryController.swift", "AstroContactNoteController.swift", "AstroReplyReminderController.swift"],
    deps = [
        "//AstroGram/AstroLiveActivity",
        "//AstroGram/AstroSettings",
        "//submodules/AsyncDisplayKit:AsyncDisplayKit",
        "//submodules/AccountContext",
        "//submodules/AlertUI",
        "//submodules/Display",
        "//submodules/ItemListUI",
        "//submodules/PresentationDataUtils",
        "//submodules/SSignalKit/SwiftSignalKit",
        "//submodules/TelegramPresentationData",
        "//submodules/TelegramCore",
        "//submodules/Postbox",
        "//submodules/TelegramUIPreferences",
    ],
    visibility = ["//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:__pkg__"],
)
