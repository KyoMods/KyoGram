#!/usr/bin/env python3
"""Regenerate the two Settings-only logos, leaving the full-bleed app icons untouched."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

from PIL import Image

ROOT = Path(__file__).resolve().parent
SVG = "{http://www.w3.org/2000/svg}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Compare checked-in RGBA pixels with a clean render.")
    args = parser.parse_args()
    source = ET.parse(ROOT / "Sources/Classic.svg")
    background = [rect for rect in source.getroot().findall(SVG + "rect")
                  if rect.get("fill") == "url(#bg)"]
    if len(background) != 1:
        raise ValueError("Expected one Classic background rect; review the new master")
    source.getroot().remove(background[0])  # Keep the plane's original paths, gradient and margins.
    ET.register_namespace("", SVG[1:-1])

    dest = ROOT / "SettingsMarks"
    if not args.check:
        dest.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as work:
        svg = Path(work) / "plane.svg"
        png = Path(work) / "plane.png"
        source.write(svg, encoding="utf-8", xml_declaration=True)
        subprocess.run(["inkscape", str(svg), "--export-width=1024", "--export-height=1024",
                        "--export-background-opacity=0", f"--export-filename={png}"], check=True)
        with Image.open(png) as render:
            mark = render.convert("RGBA")
            for name, points in (("KyoGramSettingsMark", 84), ("KyoGramSettingsRowMark", 30)):
                for scale in (2, 3):
                    size = points * scale
                    image = mark.resize((size, size), Image.Resampling.LANCZOS)
                    alpha = image.getchannel("A")
                    if alpha.getextrema() != (0, 255) or not all(0 < edge < size for edge in alpha.getbbox()):
                        raise ValueError(f"{name}: expected an opaque plane surrounded by transparent margins")
                    output = dest / f"{name}@{scale}x.png"
                    if args.check:
                        with Image.open(output) as actual:
                            if actual.size != image.size or actual.convert("RGBA").tobytes() != image.tobytes():
                                raise ValueError(f"{output.name}: pixels differ from the transparent Classic plane")
                    else:
                        image.save(output, optimize=True)


if __name__ == "__main__":
    main()
