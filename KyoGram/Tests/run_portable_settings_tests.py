#!/usr/bin/env python3
"""Exercise the platform-independent subset of the existing XCTest suites.

SwiftPM runs unmodified repository sources in an isolated temporary directory.
No packages, account, fixture downloads, or Telegram credentials are needed.
For UIKit, Xcode, signed-in or hardware tests use the appropriate product targets.
"""
import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
KYO = ROOT / "KyoGram"
SUITES = """
AppIconSelection AppearancePreset AppearanceProfiles AutoReply ChatExcerpt ChatFavoriteReactions ChatListFolderPolicy
ChatOptions ChatTextScale ContactNotes DeviceChatPins FolderRow LocalMessageHistory
LocalSendDays OrbitGeometry PreferenceUpgrade PrivacySettings ProfileCardLayout
ProfileEmojiStatusGlass ProfilePhotoRing ReplyReminder RootDock SearchWeek Settings SettingsDiscovery
SettingsLandingVisuals TouchSounds WallpaperEffectLayout
""".split()
MENU = "FolderRow OrbitGeometry SettingsDiscovery SettingsIndex SettingsLabels SettingsLandingVisuals".split()
CHAT = "submodules/TelegramUI/Components/ChatControllerInteraction"
PROFILE = "submodules/TelegramUI/Components/PeerInfo/ProfileModel"
CHAT_LIST = "submodules/ChatListUI"
CHAT_COMMON = "submodules/TelegramUI/Components/Chat/ChatMessageItemCommon"
COMPOSER = "submodules/TelegramUI/Components/Chat/ChatTextInputPanelNode"
NOTIFICATIONS = "Telegram/NotificationService"
SIGNALS = "submodules/SSignalKit/SwiftSignalKit/Source"
# Just the production Signal primitives required by the notification gate, not the
# Darwin-only scheduling and timer sources.
EXTRA_SOURCES = {
    "Sources/SwiftSignalKit": [
        f"{SIGNALS}/{name}.swift"
        for name in ("Atomic", "Bag", "Disposable", "Signal", "Signal_Single", "Signal_Take", "Subscriber")
    ],
    "Sources/ChatControllerInteraction": [f"{CHAT}/Sources/KyoTextArrivalWindow.swift"],
    "Sources/ProfileModel": [f"{PROFILE}/Sources/ProfileNameLines.swift"],
    "Sources/ChatListUI": [f"{CHAT_LIST}/Sources/KyoSearchWeekCardLayout.swift"],
    "Sources/ChatMessageItemCommon": [f"{CHAT_COMMON}/Sources/ChatMessageAuthorNameLine.swift"],
    "Sources/ChatTextInputPanelNode": [f"{COMPOSER}/Sources/KyoComposerControls.swift"],
    "Sources/KyoLyricsCore": ["submodules/TelegramUI/Sources/KyoLyricsCore.swift"],
    "Tests/RuntimePolicyTests": [
        f"{CHAT}/Tests/KyoTextArrivalWindowTests.swift",
        f"{PROFILE}/Tests/ProfileNameLinesTests.swift",
        f"{CHAT_LIST}/Tests/KyoSearchWeekCardLayoutTests.swift",
        f"{CHAT_COMMON}/Tests/ChatMessageAuthorNameLineTests.swift",
        f"{COMPOSER}/Tests/KyoComposerControlsTests.swift",
        f"{NOTIFICATIONS}/Sources/NotificationVoiceAttachmentPath.swift",
        f"{NOTIFICATIONS}/HostTests/NotificationVoiceAttachmentPathTests.swift",
        "KyoGram/Tests/KyoLyricsTests.swift",
    ],
}
PACKAGE = """// swift-tools-version: 5.7
import PackageDescription
let package = Package(name: "KyoGramPortableTests", targets: [
    .target(name: "MergeLists"), .target(name: "KyoSettings"),
    .testTarget(name: "CoverageTests", dependencies: ["KyoSettings", "MergeLists"]),
    .target(name: "SwiftSignalKit"), .target(name: "ChatControllerInteraction"), .target(name: "ProfileModel"), .target(name: "ChatListUI"), .target(name: "ChatMessageItemCommon"), .target(name: "ChatTextInputPanelNode"), .target(name: "KyoLyricsCore"),
    .testTarget(name: "RuntimePolicyTests", dependencies: ["SwiftSignalKit", "ChatControllerInteraction", "ProfileModel", "ChatListUI", "ChatMessageItemCommon", "ChatTextInputPanelNode", "KyoLyricsCore"])
])
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--swift", default=os.environ.get("SWIFT", "swift"), help="Swift toolchain executable")
    parser.add_argument("--jobs", default=2, type=int)
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    with tempfile.TemporaryDirectory(prefix="kyogram-portable-") as temp:
        p = Path(temp)
        for directory in ("Sources/KyoSettings", "Sources/MergeLists", "Tests/CoverageTests"):
            (p / directory).mkdir(parents=True)
        for f in sorted((KYO / "KyoSettings").glob("*.swift")):
            # Excluded only from this package, not the normal Apple build.
            if f.stem not in {"KyoStorageCopy", "KyoStartupStorage"}:
                shutil.copyfile(f, p / "Sources/KyoSettings" / f.name)
        for name in ("Identifiable.swift", "MergeLists.swift"):
            shutil.copyfile(ROOT / "submodules/MergeLists/Sources" / name, p / "Sources/MergeLists" / name)
        for directory, names, suffix in (("KyoSettingsUI", MENU, ""), ("Tests", SUITES, "Tests")):
            for name in names:
                file = f"Kyo{name}{suffix}.swift"
                shutil.copyfile(KYO / directory / file, p / "Tests/CoverageTests" / file)
        # This suite conditionally compiles its real UIKit cases only on iOS.
        shutil.copyfile(KYO / "Tests/KyoProfileVisualTests.swift", p / "Tests/CoverageTests/KyoProfileVisualTests.swift")
        for directory, files in EXTRA_SOURCES.items():
            dest = p / directory
            dest.mkdir(parents=True)
            for relative_path in files:
                source = ROOT / relative_path
                shutil.copyfile(source, dest / source.name)
        (p / "Package.swift").write_text(PACKAGE)
        print("Running portable preferences and runtime-policy XCTest suites (not Simulator).", flush=True)
        return subprocess.run([args.swift, "test", "--jobs", str(args.jobs)], cwd=p).returncode


if __name__ == "__main__":
    raise SystemExit(main())
