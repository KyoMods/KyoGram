#!/usr/bin/env python3
"""Extract stable settings keys and the existing English/Russian translator references."""
import argparse
import ast
import json
from pathlib import Path
import re
import sys

KYO = Path(__file__).resolve().parents[1]
SOURCE = re.compile(
    r'(?:\b[A-Za-z][A-Za-z0-9]*\.text|\bkyoLocalizedText|\bKyoSettingsLabel|\.init)\(\s*'
    r'"((?:[A-Za-z][A-Za-z0-9]*\.)+[A-Za-z][A-Za-z0-9]*)"\s*,\s*'
    r'("(?:\\.|[^"\\])*")\s*,\s*("(?:\\.|[^"\\])*")'
)
STRINGS_LINE = re.compile(
    r'^\s*("(?:\\.|[^"\\])*")\s*=\s*("(?:\\.|[^"\\])*");\s*$'
)
PLACEHOLDER = re.compile(r'\{[0-9]+\}')


def entries(root=KYO.parent):
    results = {}
    for path in sorted((root / "KyoGram" / "KyoSettingsUI").glob("*.swift")):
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


def packaged_locale_families(root):
    build = (root / "Telegram" / "BUILD").read_text(encoding="utf-8")
    match = re.search(r'^empty_languages\s*=\s*(\[[^\]]*\])', build, re.MULTILINE)
    if not match:
        raise ValueError("could not find the packaged language families in Telegram/BUILD")
    # en uses the bundled Telegram base; en and ru KyoGram defaults are inline.
    return (set(ast.literal_eval(match[1])) | {"en"}) - {"en", "ru"}


def validate_tables(source, only_settings, require_complete, root=KYO.parent):
    app = root / "Telegram" / "Telegram-iOS"
    feature = {}
    if not only_settings:
        from feature_catalog import feature_entries, without_settings_keys
        feature = without_settings_keys(feature_entries(root), source)
    known = source | feature
    required = packaged_locale_families(root) if require_complete else set()
    observed = set()
    incomplete = set()
    for table in sorted(app.glob("*.lproj/KyoGram.strings")):
        tag = table.parent.stem
        observed.add(tag)
        settings_count = 0
        feature_count = 0
        seen = set()
        for lineno, line in enumerate(table.read_text(encoding="utf-8-sig").splitlines(), 1):
            if not line.strip() or line.lstrip().startswith(("//", "/*", "*", "*/")):
                continue
            match = STRINGS_LINE.fullmatch(line)
            if not match:
                raise ValueError(f"{table}:{lineno}: expected one .strings key/value per line")
            full_key, value = (json.loads(part.replace("\\'", "'")) for part in match.groups())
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
        if tag in required and settings_count + feature_count != len(known):
            incomplete.add(tag)
        print(f"{tag}: {settings_count}/{len(source)} settings keys"
              + (f", {feature_count}/{len(feature)} other extracted KyoGram features" if feature else ""), file=sys.stderr)

    missing = required - observed
    if missing or incomplete:
        raise ValueError(f"packaged locale tables missing={sorted(missing)}, incomplete={sorted(incomplete)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check-tables", action="store_true", help="validate all bundled .strings tables")
    parser.add_argument("--settings-only", action="store_true", help="reject keys not owned by settings (isolated branch)")
    parser.add_argument("--require-complete", action="store_true", help="require every packaged locale to cover all catalogued keys")
    parser.add_argument("--root", type=Path, default=KYO.parent)
    args = parser.parse_args()
    root = args.root.resolve()
    source = entries(root)
    if args.check_tables or args.require_complete:
        try:
            validate_tables(source, args.settings_only, args.require_complete, root)
        except ValueError as exc:
            parser.exit(1, f"{exc}\n")
    else:
        print(json.dumps(source, indent=2, ensure_ascii=False, sort_keys=True))


if __name__ == "__main__":
    main()
