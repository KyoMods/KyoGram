load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "AstroSettingsUI",
    module_name = "AstroSettingsUI",
    srcs = ["AstroSettingsController.swift", "AstroSettingsHeader.swift", "AstroChatListPreferencesController.swift", "AstroProfilePreferencesController.swift", "AstroPowerPreferencesController.swift", "AstroLocalFoldersController.swift", "AstroPreviewCachePreferencesController.swift", "AstroChatEffectsPreferencesController.swift"],
    deps = [
        "//AstroGram/AstroLiveActivity",
        "//AstroGram/AstroSettings",
        "//submodules/AsyncDisplayKit:AsyncDisplayKit",
        "//submodules/AccountContext",
        "//submodules/AccountUtils",
        "//submodules/Display",
        "//submodules/ItemListUI",
        "//submodules/PresentationDataUtils",
        "//submodules/SSignalKit/SwiftSignalKit",
        "//submodules/TelegramPresentationData",
        "//submodules/Postbox",
        "//submodules/TelegramCore",
        "//submodules/TelegramUIPreferences",
    ],
    visibility = ["//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:__pkg__", "//submodules/TelegramUI:__pkg__"],
)
