load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "AstroSettingsUI",
    module_name = "AstroSettingsUI",
    srcs = ["AstroChatArchiveImport.swift", "AstroLocalSendActivityController.swift", "AstroPrivacySettingsController.swift", "AstroSettingsController.swift", "AstroSettingsHeader.swift"],
    deps = [
        "//AstroGram/AstroChatArchive",
        "//submodules/LegacyMediaPickerUI",
        "//AstroGram/AstroLiveActivity",
        "//AstroGram/AstroSettings",
        "//submodules/AsyncDisplayKit:AsyncDisplayKit",
        "//submodules/AccountContext",
        "//submodules/Display",
        "//submodules/ItemListUI",
        "//submodules/PresentationDataUtils",
        "//submodules/SSignalKit/SwiftSignalKit",
        "//submodules/TelegramCore",
        "//submodules/TelegramPresentationData",
        "//submodules/TelegramUIPreferences",
    ],
    visibility = ["//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:__pkg__"],
)
