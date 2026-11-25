# AstroGram

AstroGram is a native source fork of [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS).
Keep upstream history, modules and Bazel rules. Write code, comments, docs and
commit messages in English.

- `AstroGram/AstroSettings/` owns app-wide local preferences and their defaults.
- `AstroGram/AstroSettingsUI/` renders the native AstroGram Settings screen.
- `AstroGram/Tests/` contains the macOS persistence test.
- `Telegram/` packages the app. `submodules/` contains the upstream Swift targets.
- `build-system/` and `versions.json` define the upstream build and toolchain.

Put feature code with the feature. Start with a function or type in an existing
target. Create a Bazel target only for a real dependency or test boundary.
Keep direct dependencies explicit, visibility narrow and preferences independent
of UI. Use the existing Telegram components, navigation and SwiftSignalKit.
Keep upstream edits small and mark the affected code with `// ASTROGRAM:` or
`# ASTROGRAM:` in BUILD files. Use AstroGram for product-facing names and
`Astro` for fork-owned modules. Follow surrounding Swift conventions.

Use the commands in [BUILDING.md](AstroGram/BUILDING.md) for the application
build and the host `//AstroGram/Tests:AstroSettingsTests` target. Before handing off a change, run `git diff --check`, validate the
affected Bazel graph, run the focused tests, and build the app. For UI changes,
verify the behavior in a supported simulator or on a device when available.
Record any checks that could not run. Keep credentials in ignored local files.

See [ARCHITECTURE.md](ARCHITECTURE.md) for the integration points and
[UPSTREAM.md](AstroGram/UPSTREAM.md) for updates.
