# Building AstroGram

Use the versions in `versions.json`. Telegram 13.0 pins Xcode 26.6 and
Bazel 9.2.0. Run commands from the repository root with Xcode selected by
`xcode-select`. Restore all pinned submodules before building.

## Local simulator configuration

Prepare an ignored offline build configuration. The API values below are
placeholders for compilation. For sign-in and a Settings smoke test, use
your own [Telegram application credentials](https://core.telegram.org/api/obtaining_api_id)
in an ignored copy of the configuration. Keep the AstroGram bundle ID
distinct from Telegram's. Do not run the profile-free build on a physical
device.

```sh
mkdir -p build-input
jq '.bundle_id = "org.astrogram.local"
    | .api_id = "0"
    | .api_hash = ""
    | .team_id = ""
    | .app_specific_url_scheme = "astrogram"' \
  build-system/template_minimal_development_configuration.json \
  > build-input/astrogram-offline.json

case "$(uname -m)" in
  arm64) bazel_arch=arm64 ;;
  x86_64) bazel_arch=x86_64 ;;
  *) echo "Unsupported host architecture"; exit 1 ;;
esac
bazel_version=$(jq -r '.bazel | split(":")[0]' versions.json)
bazel="$PWD/build-input/bazel-$bazel_version-darwin-$bazel_arch"
cache_dir="$HOME/telegram-bazel-cache"

python3 build-system/Make/Make.py --cacheDir="$cache_dir" query \
  --configurationPath=build-input/astrogram-offline.json \
  --xcodeManagedCodesigning --queryArgs='//build-system:ios_sim_arm64'
```

The configuration command uses the upstream wrapper to write the local
Bazel repository and verify Xcode and Bazel. The full build uses the same
Telegram app target and the existing simulator profile setting directly.

```sh
sim_arch=sim_arm64

"$bazel" build //Telegram:Telegram -c dbg \
  --ios_multi_cpus="$sim_arch" --watchos_cpus=arm64_32 \
  --//Telegram:disableProvisioningProfiles --define=buildNumber=1 \
  --disk_cache="$cache_dir" --jobs=6 \
  --profile="$PWD/build-input/astrogram-build.json.gz"
```

Use a separate profile filename for a warm or incremental run. Keep the
same architecture, flags, cache and host conditions for timing comparisons.

## Tests and dependency graph

```sh
xctest_dir="$(xcode-select -p)/Platforms/MacOSX.platform/Developer"
"$bazel" test //AstroGram/Tests:AstroSettingsTests \
  --disk_cache="$cache_dir" --test_output=errors \
  --test_env="DYLD_LIBRARY_PATH=$xctest_dir/usr/lib" \
  --test_env="DYLD_FRAMEWORK_PATH=$xctest_dir/Library/Frameworks:$xctest_dir/Library/PrivateFrameworks"

peer_info=//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:PeerInfoScreen
"$bazel" cquery "somepath(//Telegram:Telegram, //AstroGram/AstroSettingsUI)" \
  -c dbg --ios_multi_cpus="$sim_arch" --watchos_cpus=arm64_32 \
  --//Telegram:disableProvisioningProfiles --define=buildNumber=1

"$bazel" query "labels(deps, $peer_info) intersect //AstroGram/..."
"$bazel" query 'labels(deps, //AstroGram/AstroSettingsUI)'
```

The XCTest paths are scoped to the test process. The pinned rules_swift
links against legacy Xcode selection symlinks that can be absent on macOS 26.

## Installing a successful build

Use a simulator whose CPU architecture matches the built app. If
`bazel-bin/Telegram/Telegram.ipa` is the build output, extract it and
read the bundle ID from the resulting app.

```sh
out=$(mktemp -d)
ditto -x -k bazel-bin/Telegram/Telegram.ipa "$out"
app="$out/Payload/Telegram.app"
bundle_id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")

xcrun simctl list devices available
xcrun simctl boot SIMULATOR_UDID
xcrun simctl bootstatus SIMULATOR_UDID -b
xcrun simctl install SIMULATOR_UDID "$app"
xcrun simctl launch SIMULATOR_UDID "$bundle_id"
```

In a signed-in build, open Settings, then AstroGram Settings. Toggle
**Show FAQ Shortcut** and return. Confirm the new row opens the same FAQ
as the Support section. Restart the app, verify the shortcut remains
visible, and turn it off to verify it disappears.

## Validation on Intel

The host used macOS 26.7.1, Xcode 26.6 (17F113), Swift 6.3.3,
Python 3.14.8, and the iOS 26.5 SDK. The Bazel host executable is
x86_64. The verified app build uses the ARM64 iOS simulator target.
The pinned WASI SDK uses the Intel archive on this host because the WASM
compiler runs during the build.

The original release was built before the feature was integrated. The
unmodified ARM64 attempt ran for 1,007.55 s and failed because its WASI
archive shipped an ARM64 host compiler. The unmodified x86_64 target
attempt failed during analysis in the `TelegramUI` architecture selection.
The baseline below uses the same Telegram app code with the WASI host fix.

| Build | Wall time | Bazel actions |
| --- | ---: | ---: |
| Baseline after host fix, reusing the partial build cache | 3,604.80 s | 3,156 |
| Baseline without changes | 3.17 s | 1 |
| AstroGram integrated into the baseline cache | 359.49 s | 50 |
| AstroGram without changes | 1.44 s | 1 |
| AstroGram after changing one switch label | 51.75 s | 18 |

The switch label edit recompiled `AstroSettingsUI` and rebuilt link and
package outputs. The upstream Swift modules reused cached outputs.
Restoring the label took 6.45 s and reused the cached AstroGram archive.
These are single runs with different starting cache states. There is no
matched cold-build comparison.

The baseline archive is 596,229,088 bytes and the AstroGram archive is
596,251,532 bytes. The validated simulator bundle is under
`build-input/artifacts/astrogram-arm64/Payload/Telegram.app` on the build
host. Logs and profiles are under `build-input/validation/`.

The host Bazel persistence test passed. An independent check also read
each saved value from a fresh process. The configured Bazel path reached
both fork targets from the app, and `query` found no reverse path from
`AstroSettingsUI` to `PeerInfoScreen`.

The iOS 26.5 simulator booted on Intel and rejected both ARM64 app
bundles with `Failed to find matching arch`. The x86_64 target is still
unsupported in this checkout. The first Bazel analysis blocker is the
`TelegramUI` architecture selection. The pinned FFmpeg, dav1d, and TDLib
build recipes also lack an x86_64 iOS simulator branch. UI behavior after
launch and Telegram sign-in were not verified.
