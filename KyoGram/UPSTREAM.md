# Updating Telegram

This branch integrates the [official Telegram iOS 13.5 source tag](https://github.com/TelegramMessenger/Telegram-iOS/tree/release-13.5):
`release-13.5` (tag object `f49e97d95b4e5bc4c083559b0fadda40caad666a`,
commit `4334a025cfdfcbf10ed5d98d5f07914797e7c19f`). Telegram's
[source listing](https://telegram.org/apps#telegram-for-ios) identifies the
client as GPL v2 or later. KyoGram's additions and the combined distribution
use the [GNU Affero General Public License v3.0](../LICENSE) (AGPLv3, via
GPLv2+'s upgrade option and Section 13 of GPLv3 and AGPLv3). Keep upstream
history, license notices and pinned dependencies. A source integration does not
by itself certify a device build.

## Choose a release

Start from a clean KyoGram working branch. Do not select an untagged commit
from `master`, or a historical `build-*` artifact from GitHub Releases. List
the source tags on the official remote, then inspect the selected tag and
its toolchain. On a new clone, configure the fetch remote once:

```sh
git remote add upstream https://github.com/TelegramMessenger/Telegram-iOS.git
git ls-remote --refs --tags --sort=-v:refname upstream 'refs/tags/release-*' | head
```

Fetch the intended tag (replace `VERSION`). Confirm its peeled commit and
`versions.json`. Shallow clones may need more history from the fork and
upstream before Git can verify a common ancestor. If a merge base is missing,
deepen the relevant histories; do not merge unrelated histories or replace
the whole checkout with a source snapshot.

```sh
version=VERSION
tag="release-$version"
git fetch --no-tags upstream "refs/tags/$tag:refs/tags/$tag"
git rev-parse "$tag^{commit}"
git show "$tag:versions.json"
git merge-base HEAD "$tag"
git switch -c "update/telegram-$version"
git merge --no-ff --no-commit "$tag"
```

Keep Telegram's changed behaviors when resolving conflicts. Port fork
hooks onto upstream APIs; keep preferences, compatibility identifiers, and
existing bundles/entitlements stable. In `versions.json`, keep upstream's
pins and the fork's independently verified Intel Bazel checksum for the
same Bazel version. The 13.5 pins are macOS 27, Xcode 27.1, Bazel 9.2.0.
The GitHub runner label is `xcode-27`, not `macos-27`.

## Verify the merge

Inspect changes to `.gitmodules` first. The 13.5 tree has 14 direct gitlinks;
`rlottie` was removed, `tinyasr` and `tinylid` were added, and the
`mtproto-engine` remote moved. During upstream merges keep the absolute
`https://github.com/TelegramMessenger/tgcalls.git` URL in `.gitmodules`.
The upstream relative URL would resolve under the fork owner's account.
After pulling this change, sync existing clones before updating so Git
replaces any cached submodule URL. Keep the pinned commit unchanged
unless the upstream update requires a new one:

```sh
git submodule sync --recursive
git submodule update --init --recursive --jobs 4
git submodule status --recursive
git ls-files -u
git diff --check
git diff --cached --check
python3 -B build-system/Make/PostboxImportCheck.py
python3 -B build-system/Make/QuickJSImportCheck.py
python3 -B KyoGram/Localization/settings_catalog.py --check-tables --require-complete >/dev/null
```

All submodule status prefixes must be spaces, not `-`, `+`, or `U`. The
unmerged index must be empty after staging the resolutions. Inspect
`KYOGRAM:` integrations, especially account
and App Group access, navigation and settings, translations, themes and
privacy. Test chat opening with contact sync off as well as on; check
the settings shortcut before and after restart.

Use the configured dependency query, focused tests and device build from
[BUILDING.md](BUILDING.md) on the supported Mac. Keep the two-parent merge
on the update branch until it has passed review. Do not promote it to the
working branch or publish it solely because the merge is conflict-free.
