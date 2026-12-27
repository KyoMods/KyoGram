#!/usr/bin/env python3
"""Check the iOS 15+ source catalog and verify actually packaged IPA icon resources."""
import argparse
import json
from pathlib import Path, PurePosixPath
import plistlib
import re
import struct
import zipfile


PRIMARY = "KyoGramClassic"
SETTINGS_MARKS = {"KyoGramSettingsMark": 84, "KyoGramSettingsRowMark": 30}
VARIANTS = "OLED Frost Sunset Spring Summer Autumn Halloween Christmas".split()
LEGACY = "BlackIcon BlackClassicIcon BlackFilledIcon BlueIcon BlueClassicIcon BlueFilledIcon WhiteFilledIcon New1 New2 Premium PremiumBlack PremiumTurbo".split()


def require(value, message):
    if not value:
        raise ValueError(message)


def png_size(file, *, needs_alpha=False):
    # Xcode may insert a CgBI chunk before IHDR during PNG optimization.
    require(file.read(8) == b"\x89PNG\r\n\x1a\n", "Invalid PNG signature")
    while True:
        chunk = file.read(8)
        require(len(chunk) == 8, "Missing PNG IHDR")
        length, kind = struct.unpack(">I4s", chunk)
        if kind == b"IHDR":
            require(length == 13, "Invalid PNG IHDR")
            header = file.read(13)
            width, height, _, color, _, _, _ = struct.unpack(">IIBBBBB", header)
            if needs_alpha and color not in (4, 6):
                # Optimizers can replace RGBA with a transparent palette.
                file.read(4)  # IHDR CRC
                while True:
                    length, chunk_type = struct.unpack(">I4s", file.read(8))
                    require(chunk_type not in (b"IDAT", b"IEND"), "Settings plane lost its transparency")
                    if chunk_type == b"tRNS":
                        break
                    file.read(length + 4)
            return width, height
        require(kind == b"CgBI" and length <= 64, "Unexpected PNG chunk before IHDR")
        file.read(length + 4)


def check_catalog():
    """Reject obsolete iPad 1x slots and verify all current device roles before actool."""
    directory = Path(__file__).resolve().parent / "Primary.xcassets" / f"{PRIMARY}.appiconset"
    slots = json.loads((directory / "Contents.json").read_text())["images"]
    roles = {(slot["idiom"], slot["size"], slot["scale"]) for slot in slots}
    expected = {("iphone", f"{pt}x{pt}", scale)
                for pt in (20, 29, 40, 60) for scale in ("2x", "3x")}
    expected.update(("ipad", f"{pt}x{pt}", "2x") for pt in (20, 29, 40, 76, 83.5))
    expected.add(("ios-marketing", "1024x1024", "1x"))
    require(roles == expected and len(slots) == len(expected),
            f"Primary catalog roles mismatch: obsolete={roles - expected}, missing={expected - roles}")
    filenames = set()
    for slot in slots:
        pixels = int(float(slot["size"].split("x")[0]) * int(slot["scale"].rstrip("x")))
        filenames.add(slot["filename"])
        with (directory / slot["filename"]).open("rb") as png:
            require(png_size(png) == (pixels, pixels), f"Invalid dimensions for {slot['filename']}")
    require(filenames == {png.name for png in directory.glob("*.png")},
            "Primary catalog contains unreferenced generated PNGs")
    for name, points in SETTINGS_MARKS.items():
        for scale in (2, 3):
            with (directory.parent.parent / "SettingsMarks" / f"{name}@{scale}x.png").open("rb") as png:
                require(png_size(png, needs_alpha=True) == (points * scale, points * scale),
                        f"Invalid source dimensions for {name}@{scale}x")


def check(archive):
    names = archive.namelist()
    manifests = [n for n in names if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", n)]
    require(len(manifests) == 1, "Expected exactly one top-level application bundle")
    bundle = str(PurePosixPath(manifests[0]).parent) + "/"
    info = plistlib.loads(archive.read(manifests[0]))
    def square(filename, pixels, *, needs_alpha=False):
        path = bundle + filename
        require(path in names, f"No top-level resource: {filename}")
        with archive.open(path) as raw:
            require(png_size(raw, needs_alpha=needs_alpha) == (pixels, pixels), f"{filename}: expected {pixels} x {pixels}")

    for family in ("CFBundleIcons", "CFBundleIcons~ipad"):
        declarations = info.get(family, {})
        main = declarations.get("CFBundlePrimaryIcon", {})
        require(main.get("CFBundleIconName") == PRIMARY, f"{family}: wrong primary app icon")
        main_files = main.get("CFBundleIconFiles", [])
        require(main_files, f"{family}: missing primary files")
        for stem in main_files:
            require(any(bundle + stem + suffix + ".png" in names for suffix in ("", "@2x", "@3x", "@2x~ipad", "~ipad")), f"Missing compiled primary icon {stem}")
        alternates = declarations.get("CFBundleAlternateIcons", {})
        for old in LEGACY:
            require(old in alternates, f"{family}: lost existing selection {old}")
        require("BlueIcon" in alternates["BlueIcon"].get("CFBundleIconFiles", []), f"{family}: upstream Telegram icon missing")
        for variant in VARIANTS:
            key = "KyoGram" + variant
            expected = {key + s for s in ("", "Ipad", "LargeIpad", "Notification")}
            require(expected <= set(alternates.get(key, {}).get("CFBundleIconFiles", [])), f"{family}: incomplete declaration for {key}")
    for variant in VARIANTS:
        name = "KyoGram" + variant
        for suffix, px in (("@2x", 120), ("@3x", 180), ("Ipad", 76), ("Ipad@2x", 152), ("LargeIpad@2x", 167), ("Notification", 20), ("Notification@2x", 40), ("Notification@3x", 60)):
            square(name + suffix + ".png", px)
    for name, points in SETTINGS_MARKS.items():
        for scale in (2, 3):
            square(f"{name}@{scale}x.png", points * scale, needs_alpha=True)
    for name, sizes in ((PRIMARY, (180, 270)), ("BlueIcon", (120, 180))):
        for suffix, px in zip(("@2x", "@3x"), sizes):
            square(name + suffix + ".png", px)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", nargs="?")
    parser.add_argument("--catalog-only", action="store_true", help="Run the source catalog preflight without an IPA.")
    args = parser.parse_args()
    if args.catalog_only and args.ipa:
        parser.error("--catalog-only does not accept an IPA")
    if not args.catalog_only and not args.ipa:
        parser.error("Provide an IPA or --catalog-only")
    check_catalog()
    print("Verified 14 primary app-icon slots for iOS 15+ and 4 transparent Settings mark resources.")
    if args.catalog_only:
        raise SystemExit(0)
    with zipfile.ZipFile(args.ipa) as archive:
        check(archive)
    print("Verified KyoGram Classic primary, 8 KyoGram alternates, Telegram BlueIcon, legacy selections, UIKit previews and independent Settings marks for iPhone/iPad.")
