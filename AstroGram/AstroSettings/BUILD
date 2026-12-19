load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "AstroSettings",
    module_name = "AstroSettings",
    srcs = [
        "AstroSettings.swift",
        "AstroChatListPreferences.swift",
        "AstroProfilePreferences.swift",
        "AstroPowerPreferences.swift",
        "AstroBotNoticePreferences.swift",
        "AstroLocalRoute.swift",
        "AstroLocalFolders.swift",
        "AstroPreviewCachePreferences.swift",
        "AstroChatEffectsPreferences.swift",
        "AstroPasscodeMigration.swift",
        "AstroStorageCopy.swift",
        "AstroStartupStorage.swift",
    ],
    visibility = [
        "//AstroGram/AstroSettingsUI:__pkg__",
        "//AstroGram/Tests:__pkg__",
        "//submodules/ChatListUI:__pkg__",
        "//submodules/Display:__pkg__",
        "//submodules/ShareController:__pkg__",
        "//submodules/TelegramCore:__pkg__",
        "//submodules/TelegramUI/Components/ChatTitleView:__pkg__",
        "//submodules/TelegramUI/Components/Chat/ChatMessageBubbleItemNode:__pkg__",
        "//submodules/TranslateUI:__pkg__",
        "//submodules/TelegramUI/Components/TextProcessingScreen:__pkg__",
        "//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:__pkg__",
        "//submodules/TelegramUI:__pkg__",
    ],
)
