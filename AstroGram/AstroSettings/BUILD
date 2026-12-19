load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

swift_library(
    name = "AstroSettings",
    module_name = "AstroSettings",
    srcs = [
        "AstroSettings.swift",
        "AstroMediaSettings.swift",
        "AstroPasscodeMigration.swift",
        "AstroStorageCopy.swift",
        "AstroStartupStorage.swift",
    ],
    visibility = [
        "//AstroGram/AstroSettingsUI:__pkg__",
        "//AstroGram/Tests:__pkg__",
        "//submodules/TelegramUI/Components/VideoMessageCameraScreen:__pkg__",
        "//submodules/ChatListUI:__pkg__",
        "//submodules/GalleryUI:__pkg__",
        "//submodules/TelegramUI/Components/Chat/ChatMessageInteractiveFileNode:__pkg__",
        "//submodules/TelegramUI/Components/Chat/ChatMessageTextBubbleContentNode:__pkg__",
        "//submodules/TelegramCore:__pkg__",
        "//submodules/TelegramUI/Components/ChatTitleView:__pkg__",
        "//submodules/TranslateUI:__pkg__",
        "//submodules/TelegramUI/Components/TextProcessingScreen:__pkg__",
        "//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:__pkg__",
        "//submodules/LocalMediaResources:__pkg__",
        "//submodules/LegacyMediaPickerUI:__pkg__",
        "//submodules/TelegramUI:__pkg__",
    ],
)
