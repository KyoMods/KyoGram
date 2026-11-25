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
