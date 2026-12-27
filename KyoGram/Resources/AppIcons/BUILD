# Only runtime resources, never SVG master files or generation tools.
package(default_visibility = ["//Telegram:__pkg__"])

filegroup(
    name = "PrimaryIcon",
    srcs = glob(["Primary.xcassets/**/*"]),
)

filegroup(
    name = "AlternateIcons",
    srcs = glob(["Alternates/*.alticon/*.png"]),
)

filegroup(
    name = "ClassicPreview",
    srcs = glob(["Preview/*.png"]),
)

filegroup(
    name = "SettingsMarks",
    srcs = glob(["SettingsMarks/*.png"]),
)
