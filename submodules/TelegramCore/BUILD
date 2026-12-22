load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")
load("@build_bazel_rules_apple//apple:ios.bzl", "ios_unit_test")
load("@build_bazel_rules_apple//apple/testing/default_runner:ios_test_runner.bzl", "ios_test_runner")

# KYOGRAM: Exercise the initialization decision in the host regression tests.
exports_files(["Sources/AccountManager/AstroAtomicStateInitialization.swift"], visibility = ["//KyoGram/Tests:__pkg__"])

swift_library(
    name = "TelegramCore",
    module_name = "TelegramCore",
    # Sources/**/SwiftPMGenerated holds the SwiftPM copy of the Lean core's Swift bindings
    # (SyncCore/generate-swiftpm.sh); Bazel uses the copy it generates itself.
    srcs = glob(
        ["Sources/**/*.swift"],
        exclude = ["Sources/**/SwiftPMGenerated/**"],
    ) + ["//submodules/TelegramCore/SyncCore:SyncCoreBindingsSwift"],
    copts = [
        "-warnings-as-errors",
        "-DTELEGRAM_NEWS_FEED_API",
        "-DTELEGRAM_BOT_PROFILE_WIDGET_API",
    ],
    deps = [
        "//KyoGram/AstroSettings:AstroSettings",  # KYOGRAM: observation preferences
        "//submodules/TelegramCore/SyncCore:LeanSyncCoreC",
        "//submodules/TelegramApi:TelegramApi",
        "//submodules/MtProtoKit:MtProtoKit",
        "//submodules/MediaPreuploadRegistry:MediaPreuploadRegistry",
        "//submodules/WebProxyTransport:WebProxyTransport",
        "//submodules/SSignalKit/SwiftSignalKit:SwiftSignalKit",
        "//submodules/Postbox:Postbox",
        "//submodules/CloudData:CloudData",
        "//submodules/EncryptionProvider:EncryptionProvider",
        "//submodules/CryptoUtils:CryptoUtils",
        "//submodules/NetworkLogging:NetworkLogging",
        "//submodules/Reachability:Reachability",
        "//submodules/ManagedFile:ManagedFile",
        "//submodules/Utils/RangeSet:RangeSet",
        "//submodules/Utils/DarwinDirStat",
        "//submodules/Emoji",
        "//submodules/TelegramCore/FlatBuffers",
        "//submodules/TelegramCore/FlatSerialization",
        "//submodules/MurMurHash32",
    ],
    visibility = [
        "//visibility:public",
    ],
)

swift_library(
    name = "TelegramCoreTestsLib",
    testonly = True,
    srcs = glob([
        "Tests/**/*.swift",
    ]) + ["//submodules/TelegramCore/SyncCore:SyncModelBindingsSwift"],
    copts = [
        "-DTELEGRAM_NEWS_FEED_API",
        "-DTELEGRAM_BOT_PROFILE_WIDGET_API",
    ],
    deps = [
        ":TelegramCore",
        # The Lean model server (SyncCore/Model/), for ServerModelDifferentialTests.
        "//submodules/TelegramCore/SyncCore:LeanSyncCoreC",
        "//submodules/TelegramCore/SyncCore:LeanSyncModelC",
        "//submodules/SSignalKit/SwiftSignalKit:SwiftSignalKit",
        "//submodules/TelegramApi:TelegramApi",
        "//submodules/Utils/RangeSet:RangeSet",
        "//submodules/MtProtoKit:MtProtoKit",
        "//submodules/Postbox:Postbox",
        "//submodules/WebProxyTransport:WebProxyTransport",
        # InstantPageButtonLinkStyleTests round-trips through the flatc-generated TelegramCore_* types.
        "//submodules/TelegramCore/FlatBuffers",
        "//submodules/TelegramCore/FlatSerialization",
    ],
)

ios_test_runner(
    name = "TelegramCoreTestRunner",
    device_type = "iPhone 17",
    os_version = "26.5",
)

# KyoGram's voice-source regression uses the real TelegramCore/Postbox types
# without running the unrelated multi-minute sync model suites.
swift_library(
    name = "AppleVoiceTranscriptionSourceTestsLib",
    testonly = True,
    srcs = ["Tests/AppleVoiceTranscriptionSourceTests.swift"],
    deps = [
        ":TelegramCore",
        "//submodules/Postbox:Postbox",
    ],
)

ios_unit_test(
    name = "AppleVoiceTranscriptionSourceTests",
    minimum_os_version = "15.0",
    runner = ":TelegramCoreTestRunner",
    deps = [
        ":AppleVoiceTranscriptionSourceTestsLib",
    ],
    visibility = ["//visibility:public"],
)

# With the truth sessions' outbox steps on (M6b) the suites run about 13 minutes (old path) and over 15 (core path:
# TruthFlipTests' 200 default seeds alone take 9), past a long test's 900 s: eternal (3600 s).
ios_unit_test(
    name = "TelegramCoreTests",
    timeout = "eternal",
    minimum_os_version = "15.0",
    runner = ":TelegramCoreTestRunner",
    deps = [
        ":TelegramCoreTestsLib",
    ],
    visibility = [
        "//visibility:public",
    ],
)

# The same tests with every AccountStateManager on the Lean sync core's path (`useLeanSyncCore`, read from
# LEAN_SYNC_CORE by StateSyncFixture and the tests that build a manager themselves; LeanSyncCoreHostTests run only
# here). docs/superpowers/plans/2026-10-27-lean-sync-core-m2a/run-core-tests.sh runs it by class.
ios_unit_test(
    name = "TelegramCoreTestsLeanSyncCore",
    timeout = "eternal",
    minimum_os_version = "15.0",
    runner = ":TelegramCoreTestRunner",
    env = {
        "LEAN_SYNC_CORE": "1",
    },
    deps = [
        ":TelegramCoreTestsLib",
    ],
)
