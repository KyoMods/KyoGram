# AstroGram architecture

`AstroGram` contains two Swift libraries and one host test.

```text
AstroGram/
  AstroSettings/    AstroSettings.swift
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

One configured Bazel path from the app is
`Telegram → BroadcastUploadExtension → TelegramUI → PeerInfoScreen → AstroSettingsUI`.

The storage library can be read by both the parent settings screen and the
AstroGram controller. It has an app-scoped `UserDefaults` key and defaults
to off. The controller's signal projects the stored value into the switch.
After a change, a callback refreshes the already-loaded parent list. A newly
created parent or child always reads the persisted value. The UI library uses
Telegram's presentation data and native list components.

To add a second local visual preference, define its typed property and default
in `AstroSettings.swift`, add a native list entry in the controller, and pass
the value to the code that renders the affected UI. Extend the store test to
cover the default and both persisted values. Keep feature-specific behavior
near its render or action entry point.
