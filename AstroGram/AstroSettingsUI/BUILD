load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "AstroSettingsUI",
    module_name = "AstroSettingsUI",
    srcs = [
        "AstroChatArchiveImport.swift",
        "AstroChatListPreferencesController.swift",
        "AstroLocalHistoryController.swift",
        "AstroMediaSettingsController.swift",
        "AstroPrivacySettingsController.swift",
        "AstroPowerPreferencesController.swift",
        "AstroProfilePreferencesController.swift",
        "AstroSettingsController.swift",
        "AstroSettingsHeader.swift",
    ],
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
        "//submodules/TelegramPresentationData",
        "//submodules/TelegramCore",
        "//submodules/Postbox",
        "//submodules/TelegramUIPreferences",
    ],
    visibility = ["//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:__pkg__", "//submodules/TelegramUI:__pkg__"],
)
