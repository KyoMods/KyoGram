# AyuGram feature inventory

Status: preliminary; the repository-wide audit is not complete. Do not begin a bulk implementation until the inventory has been completed and reviewed against the selected source tree and its upstream integration points.

Reference: `https://github.com/ichmagmaus111/ayugram-ios`, commit `b2dfec76ec9d1480c0ce23cfc979bd2b147cbd7e` (2026-11-10). This repository has a single visible commit; tree comparison identifies official `release-13.0.0` as the closest checked baseline: 31,819 identical tracked paths, 100 changed, 239 added and 190 absent. This does not prove exact ancestry. Paths below refer to that revision.

| ID | Feature / observed source | Default and behavior observed | Status |
| --- | --- | --- | --- |
| SPY-READ | Save read checkpoints; `submodules/TelegramCore/Sources/AYGAntiDelete/AYGSpyDataStore.swift`, `submodules/AyuGramUI/Sources/AYGSpyController.swift` | Off. Records outgoing-read watermarks, using a server timestamp when available and otherwise local observation time. Per-peer bounded checkpoints persist in a shared JSON file. Exact read time and observed time are distinct; AstroGram must not present one as the other. See [specification](specifications/observed-read.md). | IN_PROGRESS |
| SPY-SEEN | Preserve observed activity; `AYGSpyDataStore.swift`, `AYGSpyController.swift` | Off. Mirrors available activity timestamps for hidden presence states; no server-hidden exact time is recovered. Shared JSON is not account-isolated. AstroGram must restrict local observations to users in chats, show them only when exact presence is unavailable, and prefix the displayed time with `~`; see [specification](specifications/observed-presence.md). | IN_PROGRESS |
| SPY-DELETE | Retain deleted messages and media; `AYGAntiDelete/`, `AYGDeletedMessagesController.swift`, `AYGSpyController.swift` | Review retention, deletion, exclusions, quotas, import/export and privacy before implementation. | NOT_STARTED |
| SPY-EDIT | Keep edit versions and local edits; `AYGEditHistoryManager.swift`, `AYGLocalEditManager.swift`, `AYGMessageHistoryController.swift` | Detailed event, storage and edit semantics require further audit. | NOT_STARTED |
| GHOST | Read receipts, story views, presence, typing, offline and per-peer exceptions; `AYGGhostMode/`, `AYGGhostModeController.swift` | Core controls off by default; verify interaction with message sending and server state. | NOT_STARTED |
| FORWARD | Forwarding and copy restrictions; `AYGForwarding/` | Inspect the precise settings, media and protected-content behavior before specification. | NOT_STARTED |
| VIEW-ONCE | View-once media handling; `AYGViewOnce/` | Inspect lifecycle, media retention and privacy before specification. | NOT_STARTED |
| CUSTOM | Local customization, including deleted-message marks, local premium and ads; `AYGCustomization/`, `AYGCustomizationController.swift` | Each control requires individual behavior and dependencies in the completed inventory. | NOT_STARTED |
| ACCOUNTS | Account limit and selection; `AYGAccounts/`, `AYGAccountSelectorButton.swift`, `AYGAccountBackupReminder.swift` | Determine exact limits, persistence and UI integration. | NOT_STARTED |
| PUSH-EMPTY | Empty notification suppression; `Telegram/NotificationService/Sources/NotificationService.swift` | Reference changes the notification service handling of empty notifications; inspect delivery, mute and privacy behavior before deciding whether existing AstroGram handling suffices. | NOT_STARTED |
| FILTERS | Additional content-selection and filtering mechanisms; `AYGFilters/`, `AYGFiltersController.swift`, `AYGFiltersBackup.swift` | Excluded by request. Preserve Telegram's ordinary folders and filters. Audit dependencies of non-filter features separately. | EXCLUDED |

This preliminary list is not an assertion that all extra features have been identified. Each row needs further decomposition into individually testable behaviors, exact settings, triggers, supported accounts, edge cases, APIs, integration sites and validation steps.
