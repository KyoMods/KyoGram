# KyoGram architecture

`KyoGram` contains three Swift libraries, one UI library, and its test targets.

```text
KyoGram/
  KyoSettings/      33 Swift files (preferences, policies, storage/migration)
  KyoChatArchive/   KyoChatArchive.swift, KyoExportTemporaryFile.swift
  KyoLiveActivity/  KyoLiveActivity.swift
  KyoSettingsUI/    30 Swift files (native settings screens, search, previews)
  Localization/     catalog extractors & reference JSONs (401 + 143 keys)
  Resources/        AppIcons/ (primary, 8 alternates, settings marks, scripts)
  Tests/            44 Swift files (22 Bazel targets) + ChatRemoval/ + FullClient/
```

`PeerInfoScreen` and `ProfileScreen` build Telegram's Settings list. They add
a KyoGram entry before Saved Messages and push the KyoGram controller through
existing settings navigation.

```text
PeerInfoScreen / ProfileScreen -> KyoSettingsUI -> KyoSettings -> Foundation (SDK)
                                                -> KyoChatArchive
                                                -> KyoLiveActivity
KyoSettingsTests --------------------------------> KyoSettings

KyoSettingsUI -> AccountContext, AccountUtils, AlertUI, AppBundle,
                 AsyncDisplayKit, ComponentFlow, Display,
                 GlassBackgroundComponent, ItemListUI, LegacyComponents,
                 LegacyMediaPickerUI, PresentationDataUtils, SwiftSignalKit,
                 TelegramAudio, TelegramCore, TelegramPresentationData,
                 TelegramUIPreferences
```

The app storage path is `Telegram → TelegramUIFramework → KyoSettings`.
The settings screen path remains
`PeerInfoScreen → KyoSettingsUI → KyoSettings`.

The settings controller uses Telegram presentation data and native list components.
Navigation visibility and translation provider are local KyoSettings preferences. Folder placement and Apple voice transcription use Telegram shared UI preferences. The chat list hosts the existing folder component and opens Settings from a separate button on the right when navigation is hidden. Manual translation uses Telegram, its existing alternative translation request, or the iOS translation sheet. See `KyoGram/FEATURE_BEHAVIOR.md` for the reference behavior and constraints.

`KyoStartupStorage` pins the app to shared or standalone storage in an
Application Support identity file. The configured App Group is preferred; if it
is unavailable, the signed profile's groups are checked in deterministic order
against actual container access. Shared storage uses an app-specific subdirectory
and the authorized Keychain group. Standalone data stays in the app sandbox;
its Keychain namespace does not guarantee isolation when the signer shares the
default Keychain access group with other apps. A previously selected store is
never silently replaced if its group or identity becomes unavailable.

Extensions use the same selected group and open the shared store only after the
main app marks it active. In KyoGram Settings, ten logo taps open Dev Settings.
A requested first switch to shared copies and verifies the closed standalone
store before activation; the original is retained. Mode copies are independent
after the switch. Migration refuses conflicting destination data and passcode
records that require biometric key migration. All members of an App Group can
access its files; namespacing prevents accidental collisions, not access.

To add a second local visual preference, define its typed property and default
in `KyoSettings.swift`, add a native list entry in the controller, and pass
the value to the code that renders the affected UI. Extend the store test to
cover the default and both persisted values. Keep feature-specific behavior
near its render or action entry point.
