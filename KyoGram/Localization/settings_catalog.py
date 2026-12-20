#!/usr/bin/env python3
"""Extract stable settings keys and the existing English/Russian translator references."""
import argparse
import json
from pathlib import Path
import re
import sys

KYO = Path(__file__).resolve().parents[1]
APP = KYO.parent / "Telegram" / "Telegram-iOS"
SOURCE = re.compile(
    r'(?:\b[A-Za-z][A-Za-z0-9]*\.text|\bAstroSettingsLabel|\.init)\(\s*'
    r'"((?:[A-Za-z][A-Za-z0-9]*\.)+[A-Za-z][A-Za-z0-9]*)"\s*,\s*'
    r'("(?:\\.|[^"\\])*")\s*,\s*("(?:\\.|[^"\\])*")'
)
STRINGS_LINE = re.compile(
    r'^\s*("(?:\\.|[^"\\])*")\s*=\s*("(?:\\.|[^"\\])*");\s*$'
)
PLACEHOLDER = re.compile(r'\{[0-9]+\}')


def entries():
    results = {}
    for path in sorted((KYO / "AstroSettingsUI").glob("*.swift")):
        text = path.read_text(encoding="utf-8")
        for match in SOURCE.finditer(text):
            key, en, ru = match.groups()
            en, ru = json.loads(en), json.loads(ru)
            previous = results.setdefault(key, {"en": en, "ru": ru, "sources": []})
            if (previous["en"], previous["ru"]) != (en, ru):
                raise ValueError(f"{path.name}: inconsistent defaults for {key}")
            if set(PLACEHOLDER.findall(en)) != set(PLACEHOLDER.findall(ru)):
                raise ValueError(f"{path.name}: inconsistent EN/RU tokens for {key}")
            previous["sources"].append(f"{path.name}:{text.count(chr(10), 0, match.start()) + 1}")
    return results


def validate_tables(source, only_settings):
    feature = {}
    if not only_settings:
        from feature_catalog import feature_entries
        feature = feature_entries(KYO.parent)
    duplicate = set(source) & set(feature)
    if duplicate:
        raise ValueError(f"settings and other feature catalogs overlap: {sorted(duplicate)}")
    known = source | feature
    for table in sorted(APP.glob("*.lproj/KyoGram.strings")):
        settings_count = 0
        feature_count = 0
        seen = set()
        for lineno, line in enumerate(table.read_text(encoding="utf-8-sig").splitlines(), 1):
            if not line.strip() or line.lstrip().startswith(("//", "/*", "*", "*/")):
                continue
            match = STRINGS_LINE.fullmatch(line)
            if not match:
                raise ValueError(f"{table}:{lineno}: expected one .strings key/value per line")
            full_key, value = map(json.loads, match.groups())
            if full_key in seen or not full_key.startswith("KyoGram.") or not value.strip():
                raise ValueError(f"{table}:{lineno}: duplicate, missing namespace, or empty value: {full_key}")
            seen.add(full_key)
            key = full_key.removeprefix("KyoGram.")
            if key not in known:
                raise ValueError(f"{table}:{lineno}: undeclared key {full_key}")
            if set(PLACEHOLDER.findall(value)) != set(PLACEHOLDER.findall(known[key]["en"])):
                raise ValueError(f"{table}:{lineno}: {full_key} must retain all {{0}}/{{1}} tokens")
            settings_count += int(key in source)
            feature_count += int(key in feature)
        print(f"{table.parent.stem}: {settings_count}/{len(source)} settings keys"
              + (f", {feature_count}/{len(feature)} other extracted KyoGram features" if feature else ""), file=sys.stderr)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check-tables", action="store_true", help="validate all bundled .strings tables")
    parser.add_argument("--settings-only", action="store_true", help="reject keys not owned by settings (isolated branch)")
    args = parser.parse_args()
    source = entries()
    if args.check_tables:
        validate_tables(source, args.settings_only)
    else:
        print(json.dumps(source, indent=2, ensure_ascii=False, sort_keys=True))


if __name__ == "__main__":
    main()
