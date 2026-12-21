load("@build_bazel_rules_apple//apple:ios.bzl", "ios_ui_test")
load("@build_bazel_rules_apple//apple/testing/default_runner:ios_test_runner.bzl", "ios_test_runner")
load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")

# run.sh supplies a specific freshly-created simulator, overriding this runner's default.
ios_test_runner(
    name = "LoggedOutRunner",
    device_type = "iPhone 17",
    os_version = "26.5",
)

swift_library(
    name = "LoggedOutTestsLibrary",
    testonly = True,
    srcs = ["LoggedOutUITests.swift"],
    module_name = "KyoGramLoggedOutUITests",
)

# Independent of the upstream signup/deletion suite: no signup, account reset or API secrets.
ios_ui_test(
    name = "LoggedOutUITests",
    size = "large",
    minimum_os_version = "15.0",
    runner = ":LoggedOutRunner",
    test_host = "//Telegram:Telegram",
    tags = ["manual"],
    deps = [":LoggedOutTestsLibrary"],
)
