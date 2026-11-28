# AstroGram architecture

`AstroGram` contains two Swift libraries and one host test.

```text
AstroGram/
  AstroSettings/    AstroSettings.swift, AstroStartupStorage.swift
  AstroSettingsUI/  AstroSettingsController.swift
  Tests/            AstroSettingsTests.swift
```

`PeerInfoScreen` builds Telegram's Settings list. It adds one AstroGram
section and pushes the AstroGram controller through its existing settings
navigation.

```text
PeerInfoScreen -> AstroSettingsUI -> AstroSettings -> Foundation (SDK)
AstroSettingsTests ---------------> AstroSettings

AstroSettingsUI -> AccountContext, Display, ItemListUI, PresentationDataUtils,
                   SwiftSignalKit, TelegramPresentationData
```

The app storage path is `Telegram → TelegramUIFramework → AstroSettings`.
The settings screen path remains
`PeerInfoScreen → AstroSettingsUI → AstroSettings`.

The settings controller uses Telegram presentation data and native list components.
Navigation visibility and translation provider are local AstroSettings preferences. Folder placement and Apple voice transcription use Telegram shared UI preferences. The chat list hosts the existing folder component and opens Settings from a separate button on the right when navigation is hidden. Manual translation uses Telegram, its existing alternative translation request, or the iOS translation sheet. See `AstroGram/FEATURE_BEHAVIOR.md` for the reference behavior and constraints.

`AstroStartupStorage` pins the app to shared or standalone storage in an
Application Support identity file. The configured App Group is preferred; if it
is unavailable, the signed profile's groups are checked in deterministic order
against actual container access. Shared storage uses an app-specific subdirectory
and the authorized Keychain group. Standalone data stays in the app sandbox;
its Keychain namespace does not guarantee isolation when the signer shares the
default Keychain access group with other apps. A previously selected store is
never silently replaced if its group or identity becomes unavailable.

Extensions use the same selected group and open the shared store only after the
main app marks it active. In AstroGram Settings, ten logo taps open Dev Settings.
A requested first switch to shared copies and verifies the closed standalone
store before activation; the original is retained. Mode copies are independent
after the switch. Migration refuses conflicting destination data and passcode
records that require biometric key migration. All members of an App Group can
access its files; namespacing prevents accidental collisions, not access.

To add a second local visual preference, define its typed property and default
in `AstroSettings.swift`, add a native list entry in the controller, and pass
the value to the code that renders the affected UI. Extend the store test to
cover the default and both persisted values. Keep feature-specific behavior
near its render or action entry point.
