#!/usr/bin/env python3
"""Regenerate committed app icons; build machines do not need Inkscape or Pillow."""
import json
from pathlib import Path
import subprocess
import tempfile

from PIL import Image

ROOT = Path(__file__).resolve().parent
VARIANTS = "Classic OLED Frost Sunset Spring Summer Autumn Halloween Christmas".split()
ICONSET = ROOT / "Primary.xcassets/KyoGramClassic.appiconset"
# Standard roles in points. Physical files with identical dimensions are shared.
ROLES = (
    ("iphone", (20, 29, 40, 60), (2, 3)),
    # The iOS 15+ minimum deployment target supports only Retina iPads.
    # Xcode actool rejects the historical 76x76@1x home-screen role.
    ("ipad", (20, 29, 40, 76), (2,)),
    ("ipad", (83.5,), (2,)),
    ("ios-marketing", (1024,), (1,)),
)
ALT_SIZES = {
    "@2x": 120, "@3x": 180, "Ipad": 76, "Ipad@2x": 152,
    "LargeIpad@2x": 167, "Notification": 20, "Notification@2x": 40,
    "Notification@3x": 60,
}
INFO = {"author": "xcode", "version": 1}


def put_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


def put_png(image, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.Resampling.LANCZOS).save(path, optimize=True)


def primary(image):
    put_json(ICONSET.parent / "Contents.json", {"info": INFO})
    images = []
    sizes = set()
    for idiom, roles, scales in ROLES:
        for pt in roles:
            for scale in scales:
                px = int(pt * scale)
                name = f"Classic-{px}.png"
                if px not in sizes:
                    put_png(image, ICONSET / name, px)
                    sizes.add(px)
                images.append({"idiom": idiom, "size": f"{pt}x{pt}", "scale": f"{scale}x", "filename": name})
    # Prune superseded generated dimensions if the supported roles change.
    for obsolete in ICONSET.glob("Classic-*.png"):
        if obsolete.name not in {f"Classic-{size}.png" for size in sizes}:
            obsolete.unlink()
    put_json(ICONSET / "Contents.json", {"images": images, "info": INFO})
    # Explicit, unmasked UIKit preview. App icon catalogs are not UIImage resources.
    for scale in (2, 3):
        put_png(image, ROOT / "Preview" / f"KyoGramClassic@{scale}x.png", 90 * scale)


def main():
    with tempfile.TemporaryDirectory() as work:
        for variant in VARIANTS:
            source = ROOT / "Sources" / f"{variant}.svg"
            raw = Path(work) / f"{variant}.png"
            subprocess.run(["inkscape", str(source), "--export-width=1024", "--export-height=1024",
                            f"--export-filename={raw}"], check=True)
            with Image.open(raw) as rendered:
                if rendered.size != (1024, 1024) or rendered.convert("RGBA").getchannel("A").getextrema() != (255, 255):
                    raise ValueError(f"{variant}: source must be a full-bleed opaque square")
                rgb = rendered.convert("RGB")
                if variant == "Classic":
                    primary(rgb)
                else:
                    name = f"KyoGram{variant}"
                    directory = ROOT / "Alternates" / f"{name}.alticon"
                    for suffix, size in ALT_SIZES.items():
                        put_png(rgb, directory / f"{name}{suffix}.png", size)


if __name__ == "__main__":
    main()
