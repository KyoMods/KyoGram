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
AppearancePreset AppearanceProfiles ChatExcerpt ChatFavoriteReactions ChatListFolderPolicy
ChatOptions ChatTextScale ContactNotes DeviceChatPins FolderRow LocalMessageHistory
LocalSendDays OrbitGeometry PreferenceUpgrade PrivacySettings ProfileCardLayout
ProfileEmojiStatusGlass ProfilePhotoRing ReplyReminder RootDock SearchWeek SettingsDiscovery
SettingsLandingVisuals TouchSounds WallpaperEffectLayout
""".split()
MENU = "FolderRow OrbitGeometry SettingsDiscovery SettingsIndex SettingsLabels SettingsLandingVisuals".split()
PACKAGE = """// swift-tools-version: 5.7
import PackageDescription
let package = Package(name: "KyoGramPortableTests", targets: [
    .target(name: "MergeLists"), .target(name: "AstroSettings"),
    .testTarget(name: "CoverageTests", dependencies: ["AstroSettings", "MergeLists"])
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
        for directory in ("Sources/AstroSettings", "Sources/MergeLists", "Tests/CoverageTests"):
            (p / directory).mkdir(parents=True)
        for f in sorted((KYO / "AstroSettings").glob("*.swift")):
            # Excluded only from this package, not the normal Apple build.
            if f.stem not in {"AstroStorageCopy", "AstroStartupStorage"}:
                shutil.copyfile(f, p / "Sources/AstroSettings" / f.name)
        for name in ("Identifiable.swift", "MergeLists.swift"):
            shutil.copyfile(ROOT / "submodules/MergeLists/Sources" / name, p / "Sources/MergeLists" / name)
        for directory, names, suffix in (("AstroSettingsUI", MENU, ""), ("Tests", SUITES, "Tests")):
            for name in names:
                file = f"Astro{name}{suffix}.swift"
                shutil.copyfile(KYO / directory / file, p / "Tests/CoverageTests" / file)
        (p / "Package.swift").write_text(PACKAGE)
        print(f"Running {len(SUITES)} existing XCTest suites on the host (not Simulator).", flush=True)
        return subprocess.run([args.swift, "test", "--jobs", str(args.jobs)], cwd=p).returncode


if __name__ == "__main__":
    raise SystemExit(main())
