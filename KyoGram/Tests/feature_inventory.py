#!/usr/bin/env python3
"""Generate a test-planning inventory, not a feature pass/fail report."""
import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / "KyoGram/KyoSettings"
UI = ROOT / "KyoGram/KyoSettingsUI"
DOC = ROOT / "KyoGram/Tests/FeatureInventory.md"

# fixture describes exercising the actual user feature, not the environment
# needed for the family-level suites. XCTest abbreviations below are Bazel targets.
ACCOUNT = "Signed-in simulator; appropriate chat/content"
DEVICE = "iPhone + test account"
MIXED = "Signed-in simulator + device cases below"
FAMILIES = {
    "AppIcon": (ACCOUNT, "AppIconSelectionTests"),
    "AppearancePalettePreset AppearanceAccent AppearanceBubbleShape AppearanceSenderColors AppearanceProfile":
        (ACCOUNT, "AppearanceProfilesTests DetailedThemeTests"),
    "ChatEffect": (ACCOUNT, "SettingsTests WallpaperEffectLayoutTests"),
    "InlineButtonGlass": (ACCOUNT, "SettingsTests"),
    "ChatListOption": (ACCOUNT, "SettingsTests"),
    "ChatOption MessageMenuOption MessageSwipeChoice StickerSize SavedForwardOptions":
        (ACCOUNT, "SettingsTests"),
    "ChatTextScale SmartFolder": (ACCOUNT, "SettingsTests"),
    "RoundCamera StoryCamera RoundBitrate CapturedPhotoJPEG ChatVideoProfile":
        (DEVICE, "SettingsTests"),
    "OutgoingPhotoSize OutgoingPhotoQuality": (ACCOUNT, "SettingsTests PhotoCompressionTests"),
    "PowerOption": (DEVICE, "SettingsTests"),
    "PreviewCleanupInterval PreviewCleanupCategory": (ACCOUNT, "SettingsTests"),
    "ProfileOption": (ACCOUNT, "SettingsTests"),
    "ProfileDecoration": (ACCOUNT, "SettingsTests ProfileEmojiStatusGlassTests ProfileCardLayoutTests"),
    "TouchSoundChoice": (DEVICE, "SettingsTests"),
    "TranslationProvider": (MIXED, "SettingsTests"),
}
HINTS = {"Kyo" + k: spec for keys, spec in FAMILIES.items() for k in keys.split()}

# In addition to persisted enums, capture direct switches, actionable rows and
# menu destinations. Rows that only explain a feature are deliberately omitted.
SCREENS = {
    "SettingsEntry": ("SettingsIndex", MIXED, "SettingsDiscoveryTests SettingsTests"),
    "MediaSettingsEntry": ("MediaSettingsController", MIXED, "SettingsTests PhotoCompressionTests"),
    "DevEntry": ("SettingsController", DEVICE, "SettingsTests"),
    "ProfilePreferenceEntry": ("ProfilePreferencesController", ACCOUNT, "ProfileCardLayoutTests"),
    "LocalSendActivityEntry": ("LocalSendActivityController", ACCOUNT, "LocalSendDaysTests"),
    "TouchSoundEntry": ("TouchSoundController", DEVICE, "SettingsTests"),
    "AppearanceChoice": ("AppearancePreferencesController", ACCOUNT, "AppearanceProfilesTests"),
    "PreviewCleanupEntry": ("PreviewCachePreferencesController", ACCOUNT, "SettingsTests"),
}


def enum_cases(source, name):
    """Read declarative cases at enum-body indentation, never switch branches."""
    start = re.search(r"(?m)^(?:(?:private|public|internal) )?enum " + name + r"\b[^\n{]*\{\s*\n", source)
    if not start:
        raise ValueError(f"{name}: declaration not found")
    body = source[start.end():].split("\n}", 1)[0]
    cases = []
    for line in body.splitlines():
        # Drop a case's associated values before separating grouped declarations.
        if line.startswith("    case "):
            tokens = re.sub(r"\([^)]*\)", "", line.split("//")[0][9:])
            for entry in tokens.split(","):
                match = re.fullmatch(r"\s*(\w+)(?:\s*=\s*[^,]+)?\s*", entry)
                if not match:
                    raise ValueError(f"unrecognised case in {name}: {line}")
                cases.append(match[1])
    if not cases or len(cases) != len(set(cases)):
        raise ValueError(f"{name}: empty/duplicate case list")
    return cases


def related(tests, targets):
    names = ["Kyo" + x for x in tests.split()]
    for name in names:
        if name not in targets:
            raise ValueError("Missing Bazel test label: //KyoGram/Tests:" + name)
    return ", ".join(f"`{name}`" for name in names)


def display_row(name, path, values, fixture, targets):
    listing = ", ".join(f"`{s}`" for s in values)
    return f"| [{name}](../../{path.relative_to(ROOT).as_posix()}) | {listing} | {fixture} | {targets} |"


def inventory():
    build = (ROOT / "KyoGram/Tests/BUILD").read_text()
    targets = set(re.findall(r'(?:swift_test|ios_unit_test)\(\s*name\s*=\s*"([^"]+)"', build))
    result = []
    seen = set()
    for path in sorted(CORE.glob("*.swift")):
        source = path.read_text()
        names = re.findall(r"(?m)^public enum (Kyo\w+): [^\n{]*\bCaseIterable\b", source)
        if path.name == "KyoSettings.swift":
            names.append("KyoTranslationProvider")
        for name in names:
            if name not in HINTS:
                raise ValueError("Classify the new settings enum: " + name)
            seen.add(name)
            fixture, suites = HINTS[name]
            result.append(display_row(name, path, enum_cases(source, name), fixture, related(suites, targets)))
    if seen != set(HINTS):
        raise ValueError("Settings sources changed: " + str(seen.symmetric_difference(HINTS)))
    for name, (controller, fixture, suites) in SCREENS.items():
        path = UI / f"Kyo{controller}.swift"
        values = [x for x in enum_cases(path.read_text(), "Kyo" + name)
                  if not x.endswith(("Description", "Header")) and x not in
                  {"description", "method", "summary", "information", "previewStatus"}]
        result.append(display_row(name, path, values, fixture, related(suites, targets)))
    path = UI / "KyoPrivacySettingsController.swift"
    # Direct privacy rows don't use option enums: disabled informational rows
    # are distinct from switches disabled *conditionally* by Ghost Mode.
    privacy = []
    for line in path.read_text().splitlines():
        m = re.search(r'KyoPrivacyEntry\(stableId: (\d+), title: (.*)', line)
        if not m or "enabled: false" in line:
            continue
        key = re.search(r'language\.text\("Privacy\.(\w+)"|strings\.(\w+)', m[2])
        if key:
            privacy.append(key[1] or key[2])
        elif "editableText:" in line:
            privacy.append("editStopWords")
        else:
            raise ValueError("unclassified privacy control: " + m[1])
    if not privacy:
        raise ValueError("No direct privacy controls found")
    result.append(display_row("Privacy settings", path, privacy, MIXED,
                              related("PrivacySettingsTests NotificationPrivacyTests", targets)))
    return result, targets


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if committed inventory is stale")
    args = parser.parse_args()
    rows, _ = inventory()
    intro = """# KyoGram feature test inventory

Generated with `python3 KyoGram/Tests/feature_inventory.py` (stdout); use
`--check` to detect drift. Rows are configuration families, choices and
navigation points, **not counts of working features**. The referenced Bazel
targets are related suites (`//KyoGram/Tests:`); their presence does not mean
every choice was exercised, a test ran, or the real screen rendered correctly.
No run status is inferred from checking this file.

| Family / source | Declared settings, choices or routes | End-to-end environment | Related suites (partial) |
| --- | --- | --- | --- |"""
    footer = """
## Execute through the user's entry point

* **Host XCTest:** `python3 KyoGram/Tests/run_portable_settings_tests.py` runs
  the portable product sources and existing UI-model/policy suites from this
  checkout. Pass `--swift /path/to/swift` when Swift is not on PATH. It is not
  the UIKit simulator, build, storage or account test suite.

* **No login:** run the UIKit component targets in the visual workflow for
  bubble glow and glass, inline buttons and text transitions. These use
  production UI components, not the settings-to-chat path. Host geometry,
  formatting, search, persistence and policy tests likewise cannot prove pixels.
* **Signed-in simulator:** open Telegram Settings → KyoGram and use the real
  row, return to its target screen, compare off/on/off with the same content,
  reopen and confirm persistence. Check both day/night; for motion record
  frames. Use an isolated test account, a direct chat with incoming/outgoing
  messages, a group with several authors, and a subscribed channel with posts,
  an actual sponsored card, an inline keyboard and a poll with visible results.
  Use an empty and a populated chat, gifts/status where required, two accounts
  for cross-account navigation; otherwise report **missing fixture**, not pass.
* **Device:** validate microphones, cameras/lenses/frame rates, silent switch,
  lock/unlock, APNs and background audio/live activity, thermal/refresh limits,
  on-device Speech dictionaries and real biometric/keychain behavior. Simulated
  settings/policies are not proof those services work on the phone.
* **Other entry points:** chat long-press for quick replies and per-chat
  settings; chat list context menu for notes and reminders; Files sheet for
  theme/archive import/export; local folders for create, lock, open/back and
  remove; profile for names, glass, rings and gifts. They require content;
  some surfaces are actions, not enum-backed switches. This inventory does not
  enumerate stock Telegram or claim every runtime path.
* Record commit, runtime, content preconditions and observed result for each
  executed case; no account or credential data in traces. See
  [chat effects acceptance](ChatEffectsDeviceSmoke.md) for visual oracles.
"""
    output = intro + "\n" + "\n".join(rows) + "\n" + footer
    if args.check:
        if DOC.read_text() != output:
            raise SystemExit("FeatureInventory.md is stale; regenerate from feature_inventory.py")
        print(f"{len(rows)} settings families/routes; generated inventory is current")
    else:
        print(output, end="")


if __name__ == "__main__":
    main()
