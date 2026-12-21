# Building KyoGram

Telegram 13.5 pins macOS 27, Xcode 27.1 and Bazel 9.2.0 in `versions.json`.
Build the app on an Apple Silicon Mac with the pinned Xcode selected. Linux
can run the source-level checks below, but not the device IPA build. Restore
the release's pinned submodules as described in [UPSTREAM.md](UPSTREAM.md).

## Local simulator configuration

Prepare an ignored offline build configuration. The API values below are
placeholders for compilation. For sign-in and a Settings smoke test, use
your own [Telegram application credentials](https://core.telegram.org/api/obtaining_api_id)
in an ignored copy of the configuration. Keep the KyoGram bundle ID
distinct from Telegram's. Do not run the profile-free build on a physical
device.

```sh
mkdir -p build-input
jq '.bundle_id = "org.astrogram.local"
    | .api_id = "0"
    | .api_hash = ""
    | .team_id = ""
    | .app_specific_url_scheme = "kyogram"' \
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

## Local iPhone configuration

Keep the device configuration in the ignored `build-input/` directory. Copy
the offline configuration once, then edit `api_id` and `api_hash` with your
own values from Telegram. Use a bundle ID registered for your signing team;
the existing `org.astrogram.local` identifier is only a local default.

```sh
jq '.enable_siri = true | .enable_icloud = true' \
  build-input/astrogram-offline.json > build-input/astrogram-device.json
chmod 600 build-input/astrogram-device.json
${EDITOR:-vi} build-input/astrogram-device.json
```

The device config retains Telegram's Siri and iCloud entitlements. This
corporate release build also requests APNs Production; the signing team must
provision Siri, APNs Production, and the `iCloud.<bundle_id>` container.

`Make.py` consumes this JSON through `--configurationPath`. The Telegram API
credentials are compiled into the app, so do not commit the configuration or
share the resulting IPA publicly. Confirm the values are present without
printing them:

```sh
python3 - <<'PY'
import json
from pathlib import Path
c = json.loads(Path("build-input/astrogram-device.json").read_text())
assert c["api_id"].isdigit() and int(c["api_id"]) > 0
assert len(c["api_hash"]) == 32
print("Telegram API credentials are configured.")
PY
```

Build a profile-free optimized device IPA using Telegram's release preset and
the existing Bazel disk cache. The unsigned packaging override is needed only
because the pinned Apple rules require profiles for device IPA packaging even
when signing is disabled. A temporary copy below keeps the pinned rules untouched.

Before building, copy the device JSON values into the local Bazel configuration
repository. This uses Telegram's own `BuildConfiguration` serializer, but skips
profile resolution because this build is unsigned. Do not print the variables
file: it contains the API hash.

Set `enable_communication_notifications` to `true` in the ignored device JSON
only when the provisioning profile permits the communication notifications
entitlement. The signer must also include that entitlement in the signed app;
the unsigned IPA alone cannot prove the final signature includes it.

```sh
KYO_BAZEL="$bazel" python3 - <<'PY'
import os, sys
sys.path.insert(0, "build-system/Make")
from BuildConfiguration import build_configuration_from_json

config = build_configuration_from_json("build-input/astrogram-device.json")
assert config.api_id.isdigit() and int(config.api_id) > 0
assert len(config.api_hash) == 32
config.write_to_variables_file(
    bazel_path=os.environ["KYO_BAZEL"],
    use_xcode_managed_codesigning=False,
    aps_environment="production",
    path="build-input/configuration-repository/variables.bzl",
)
print("Local Bazel configuration updated.")
PY
```

```sh
python3 build-system/Make/PostboxImportCheck.py
python3 build-system/Make/QuickJSImportCheck.py
override=$(mktemp -d "$PWD/build-input/rules-apple-unsigned.XXXXXX")
cp -R build-system/bazel-rules/rules_apple/. "$override/"
patch -d "$override" -p1 < .github/ci/rules-apple-unsigned.patch
"$bazel" build //Telegram:Telegram --define=wr_engine_jsc=1 \
  -c opt --ios_multi_cpus=arm64 --watchos_cpus=arm64_32 \
  --//Telegram:disableProvisioningProfiles --features=disable_legacy_signing \
  --override_module="rules_apple=$override" --define=buildNumber=1 \
  --disk_cache="$HOME/telegram-bazel-cache" --jobs=6 \
  --apple_generate_dsym --output_groups=+dsyms \
  --@rules_rust//rust/settings:lto=fat \
  --features=swift.opt_uses_wmo --features=swift.opt_uses_osize \
  --features=dead_strip --objc_enable_binary_stripping
python3 build-system/Make/ICUImportCheck.py bazel-bin/Telegram/Telegram.ipa
python3 build-system/Make/JSCImportCheck.py release_arm64 bazel-bin/Telegram/Telegram.ipa
```

The output is `bazel-bin/Telegram/Telegram.ipa`; copy it to a versioned file
under the ignored `build-input/artifacts/` directory before another build.
This profile-free command uses the prepared local configuration repository.
If `api_id`, `api_hash`, `bundle_id`, `team_id` or `app_group_id` changes, rerun the
configuration step above and rebuild. The release preset is resource intensive
on Intel; the observed WMO passes for `TelegramApi`, `TelegramCore` and
`TelegramUI` each took several minutes. No simulator target is involved.

For signing, configure the same authorized App Group for the app and each
extension. The local `app_group_id` is preferred when accessible; otherwise
KyoGram checks the groups listed in the embedded profile against actual
container access. A dedicated group is preferable, but iOS does not let the app
reliably determine whether other apps share a group. Any member can read the
shared container. KyoGram uses an app-specific directory to avoid accidental
collisions, not to provide confidentiality from other members.

Keychain access is checked separately. The original team-prefixed group is used
when entitled; otherwise an authorized App Group can serve as a Keychain access
group. Signing must grant compatible groups to all relevant extensions.
APNs and other capabilities depend on the signed entitlements and profiles.

The configuration command uses the upstream wrapper to write the local
Bazel repository and verify Xcode and Bazel. The full build uses the same
Telegram app target and the existing simulator profile setting directly.

```sh
sim_arch=sim_arm64

"$bazel" build //Telegram:Telegram --define=wr_engine_jsc=1 -c dbg \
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
"$bazel" test //KyoGram/Tests:AstroSettingsTests \
  --disk_cache="$cache_dir" --test_output=errors \
  --test_env="DYLD_LIBRARY_PATH=$xctest_dir/usr/lib" \
  --test_env="DYLD_FRAMEWORK_PATH=$xctest_dir/Library/Frameworks:$xctest_dir/Library/PrivateFrameworks"

peer_info=//submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen:PeerInfoScreen
"$bazel" cquery "somepath(//Telegram:Telegram, //KyoGram/AstroSettingsUI)" \
  -c dbg --ios_multi_cpus="$sim_arch" --watchos_cpus=arm64_32 \
  --//Telegram:disableProvisioningProfiles --define=buildNumber=1

"$bazel" query "labels(deps, $peer_info) intersect //KyoGram/..."
"$bazel" query 'labels(deps, //KyoGram/AstroSettingsUI)'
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

In a signed-in build, open Settings, then KyoGram Settings and verify
the available preferences and Dev Settings.

## Historical validation: Telegram 13.0 on Intel

These observations are for the former base, not a 13.5 build result.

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

## GitHub Actions

The manual `KyoGram` workflow (`.github/workflows/astrogram.yml`) builds an
unsigned ARM64 device IPA on the GitHub-hosted `xcode-27` runner. It checks the
main app name and version, then copies the verified IPA byte-for-byte to
`KyoGram.ipa` and uploads it at the root of the `KyoGram` artifact (download: `KyoGram.zip`). The existing bundle ID, signing inputs and `astrogram://` route are
retained for upgrades; the new route is `kyogram://`.

Without configured API credentials the workflow uses placeholders and the IPA
cannot sign in. The previous `ASTRO_API_ID`, `ASTRO_API_HASH`, `ASTRO_TEAM_ID`
and `ASTRO_BUNDLE_ID` repository settings still apply. The workflow caches only
downloaded public dependencies, not compiled application outputs. An IPA built
with real credentials contains them; limit artifact access accordingly.
