<p align="center">
  <img src="docs/kyogram-icon.png" width="112" height="112" alt="KyoGram Classic app icon">
</p>

<h1 align="center">KyoGram</h1>

<p align="center">
  An unofficial Telegram client for iOS by <a href="https://github.com/KyoMods">KyoMods</a>.
</p>

KyoGram is built on Telegram for iOS 13.5. Open **Settings → KyoGram Settings** to customize your chat layout and app icon. You can also pin chats on just this device and export selected messages you wrote.

## Make it yours

- **Home Screen icon:** open **Appearance → App Icon** in KyoGram Settings. Choose Classic, OLED, Frost, Sunset, Spring, Summer, Autumn, Halloween or Christmas. The original Telegram icon is the last option. The KyoGram settings button keeps its Classic icon regardless of your Home Screen choice.
- **Chat appearance:** preview day and night conversation layouts, choose compact chat rows or keep message previews to one line. [Appearance and presets](KyoGram/APPEARANCE_PRESETS.md)
- **Profile cards:** give ordinary iPhone profiles a roomier portrait layout without changing what other people see. [Supported screens](KyoGram/PROFILE_CARD.md)
- **Local chat tools:** long-press a chat to pin it on this device without changing Telegram's synced pins. In a private chat, save an excerpt of your own text messages through Files. [Pins and message exports](KyoGram/LOCAL_CHAT_ARCHIVES.md)

## Get an iPhone build

1. Open the [KyoGram build workflow](https://github.com/KyoMods/KyoGram/actions/workflows/kyogram.yml) and pick a successful run on `main`.
2. Download **KyoGram** under **Artifacts** and unzip it to get `KyoGram.ipa`. Build artifacts expire after seven days.
3. The IPA is **unsigned**. To install it, sign the app and its extensions with compatible provisioning profiles and App Groups. A build made with placeholder Telegram API credentials cannot sign in; signing alone does not change those credentials. See the [device build and signing guide](KyoGram/BUILDING.md).

## Build from source

```sh
git clone --recurse-submodules https://github.com/KyoMods/KyoGram.git
cd KyoGram
```

Already have a clone from before the `tgcalls` URL fix? After pulling the update, run:

```sh
git submodule sync --recursive
git submodule update --init --recursive
```

Follow [Building KyoGram](KyoGram/BUILDING.md) for the simulator, device configuration and tests. The device build needs an Apple Silicon Mac with the toolchain pinned in [versions.json](versions.json). For Telegram updates and dependency revisions, see [Updating Telegram](KyoGram/UPSTREAM.md).

## Upstream and licensing

KyoGram is independent of Telegram. KyoGram's additions and modifications are licensed under the [GNU Affero General Public License v3.0](LICENSE) (AGPLv3), and the combined work is distributed under AGPLv3. This branch is based on [Telegram for iOS, release 13.5](https://github.com/TelegramMessenger/Telegram-iOS/tree/release-13.5), which Telegram lists under [GPL v2 or later](https://telegram.org/apps#telegram-for-ios). Under GPLv2+'s upgrade option and Section 13 of GPLv3 and AGPLv3, upstream Telegram code may be combined under AGPLv3 while retaining its own copyright and license notices; bundled dependencies also retain their respective license notices. For upstream developer requirements and compilation instructions, see the [original README](https://github.com/TelegramMessenger/Telegram-iOS/blob/release-13.5/README.md).
