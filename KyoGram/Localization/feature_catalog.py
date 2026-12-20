#!/usr/bin/env python3
"""Extract KyoGram's non-settings localization defaults from the tracked Swift sources."""
import argparse
import json
from pathlib import Path
import re
import subprocess

LITERAL = r'"(?:\\.|[^"\\])*"'
KEY = r'(?:[A-Za-z][A-Za-z0-9]*\.)+[A-Za-z][A-Za-z0-9]*'
DIRECT = r'kyoText|kyoLocalizedText|kyoStartupText'
LOCAL_ALIAS = re.compile(r'let tr: \(String, String, String\) -> String = \{ \w+\.kyoText\(\$0, \$1, \$2\) \}')
PLACEHOLDER = re.compile(r'\{[0-9]+\}')


def feature_entries(root):
    paths = subprocess.check_output(
        ["git", "-C", str(root), "ls-files", "-z", "--", "*.swift"]
    ).decode("utf-8").split("\0")
    result = {}
    for location in paths:
        if not location or location.startswith("KyoGram/AstroSettingsUI/"):
            continue
        path = root / location
        if not path.is_file():
            continue
        content = path.read_text(encoding="utf-8")
        if not re.search(r'\b(?:' + DIRECT + r')\b', content):
            continue
        names = DIRECT + (r'|tr' if LOCAL_ALIAS.search(content) else '')
        start = r'\b(?:' + names + r')\(\s*"(' + KEY + ')"'
        template = re.compile(start + r'\s*,\s*(' + LITERAL + r'|[a-z][A-Za-z0-9]*)\s*,\s*(' + LITERAL + r')')
        count = len(re.findall(start, content))
        matches = list(template.finditer(content))
        if count != len(matches):
            raise ValueError(f"{location}: {count - len(matches)} nonliteral fallbacks need a manual audit")
        for match in matches:
            key, en, ru = match.groups()
            if not en.startswith('"'):
                # Existing widget defaults are given names so serializers can
                # distinguish them from actual localized values.
                bindings = re.findall(r'\blet\s+' + re.escape(en) + r'\s*=\s*(' + LITERAL + ')', content)
                if len(bindings) != 1:
                    raise ValueError(f"{location}: English default {en} is unresolved")
                en, = bindings
            en, ru = json.loads(en), json.loads(ru)
            entry = result.setdefault(key, {"en": en, "ru": ru, "sources": []})
            if (entry["en"], entry["ru"]) != (en, ru):
                raise ValueError(f"{location}: conflicting presets for {key}")
            if set(PLACEHOLDER.findall(en)) != set(PLACEHOLDER.findall(ru)):
                raise ValueError(f"{location}: localization arguments differ for {key}")
            entry["sources"].append(f"{location}:{content.count(chr(10), 0, match.start()) + 1}")
    return result


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    args = cli.parse_args()
    print(json.dumps(feature_entries(args.root.resolve()), indent=2, ensure_ascii=False, sort_keys=True))
