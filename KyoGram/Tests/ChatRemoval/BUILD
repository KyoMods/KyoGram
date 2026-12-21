load("@build_bazel_rules_swift//swift:swift.bzl", "swift_test")

swift_test(
    name = "ChatRemovalSelectionTests",
    srcs = [
        "ChatRemovalSelectionTests.swift",
        "//submodules/TelegramUI:Sources/KyoChatDeleteSelection.swift",
        "//submodules/TelegramUI/Components/Chat/ChatMessageItemView:Sources/ChatMessageRemovalVisibility.swift",
    ],
)
