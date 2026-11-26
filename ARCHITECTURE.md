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
navigation. The optional shortcut opens the same FAQ action as the original
row under Support.

```text
PeerInfoScreen -> AstroSettingsUI -> AstroSettings -> Foundation (SDK)
PeerInfoScreen -------------------> AstroSettings
AstroSettingsTests ---------------> AstroSettings

AstroSettingsUI -> AccountContext, Display, ItemListUI, PresentationDataUtils,
                   SwiftSignalKit, TelegramPresentationData
```

The app storage path is `Telegram → TelegramUIFramework → AstroSettings`.
The settings screen path remains
`PeerInfoScreen → AstroSettingsUI → AstroSettings`.

The storage library can be read by both the parent settings screen and the
AstroGram controller. It has an app-scoped `UserDefaults` key and defaults
to off. The controller's signal projects the stored value into the switch.
After a change, a callback refreshes the already-loaded parent list. A newly
created parent or child always reads the persisted value. The UI library uses
Telegram's presentation data and native list components.

`AstroStartupStorage` pins the app to shared or standalone storage in a small
private Application Support identity file. Shared mode requires both the
configured App Group container and the separate team Keychain access group.
The database lives below `AstroGram/<bundle-id>` inside that group. Standalone
mode uses the app's private Application Support directory and a stable,
app-private Keychain scope. If access to a previously selected store disappears
or changes, startup fails closed instead of opening an empty database. Extensions
continue using shared storage only and return their existing unavailable/empty
results when their signed capabilities do not grant access.

The App Group ID is supplied by the local build configuration and is independent
of the bundle ID and Team ID. The main app and its six extensions receive
matching group entitlements; their Keychain entitlement is generated separately
from the signing team and main bundle ID. Reserve a configured group exclusively
for AstroGram because every authorized group member can access its container.

To add a second local visual preference, define its typed property and default
in `AstroSettings.swift`, add a native list entry in the controller, and pass
the value to the code that renders the affected UI. Extend the store test to
cover the default and both persisted values. Keep feature-specific behavior
near its render or action entry point.
