# Updating Telegram

The base is Telegram 13.0, annotated tag `release-13.0.0`, commit
`f1dd7a2dbd02cbbf513e75d5695d8d36d1cf5838`. The tag object is
`d417ab5a62a6def8cafcbad05c76d9c4fea501a7`. It is the newest release tag
whose `versions.json` pins Xcode 26.6 and macOS 26. The newer 13.1 through
13.2 release tags pin Xcode 27.1 and macOS 27.

[Telegram's source listing](https://telegram.org/apps#telegram-for-ios)
links to [TelegramMessenger/Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS).
GitHub's repository metadata reports `fork: false`. The local full clone
matches the peeled remote tag. Upstream files, history, license notices and
all 13 pinned submodule revisions are retained. The official source listing
identifies the iOS client as GPL v2 or later.

Start from a clean KyoGram checkout. Verify the tag and its toolchain
requirements before merging.

```sh
git remote get-url upstream
git fetch upstream --tags
git ls-remote upstream 'refs/tags/release-VERSION*'
git show release-VERSION:versions.json
git switch -c update/telegram-VERSION
git config branch.update/telegram-VERSION.remote upstream
git merge --no-ff --no-commit release-VERSION
```

Review the merge and any recorded rerere resolutions. Review all
`KYOGRAM:` and legacy `ASTROGRAM:` sites and confirm that Telegram's settings route, settings
list still fit the integration. Resolve conflicts according
to the intended behavior, then stage the resolutions.

```sh
git submodule sync --recursive
git submodule update --init --recursive --jobs 8
git submodule status --recursive
git diff --check
git diff --cached --check
```

The branch's remote controls how Git resolves relative submodule URLs.
Keeping it on `upstream` resolves the two sibling repos under
`TelegramMessenger`. Enable `git config --local rerere.enabled true` on a
new checkout. Submodule status should have no entries prefixed with
`-`, `+`, or `U`.

Run the configured graph query, test and app build from [BUILDING.md](BUILDING.md).
Check the shortcut with the switch off, on, and after an app restart.
Commit the merge on the update branch, then bring it into `astrogram`
once verified.

A merge preview against `release-13.1` merged the feature integration
without textual conflicts. It reported a conflict in `versions.json`,
where upstream changed the Xcode and macOS pins near the Intel Bazel
digest. Keep the selected release's toolchain requirements and verify the
Intel digest against the matching official Bazel release. The preview
left the baseline unchanged. It did not build the new release.
