# Feature parity

The inventory is preliminary. Observed online activity and read-date caching are integrated but are not yet fully verified or equivalent to all reference behavior. `VERIFIED` requires implementation, available successful checks and comparison with the pinned reference.

| ID | Status |
| --- | --- |
| SPY-READ | IN_PROGRESS |
| SPY-SEEN | IN_PROGRESS |
| SPY-DELETE | NOT_STARTED |
| SPY-EDIT | NOT_STARTED |
| GHOST | IN_PROGRESS (core controls implemented; device parity unverified) |
| FORWARD | NOT_STARTED |
| VIEW-ONCE | NOT_STARTED |
| CUSTOM | NOT_STARTED |
| ACCOUNTS | NOT_STARTED |
| SPY-MEDIA | NOT_STARTED |
| SPY-TRANSFER | NOT_STARTED |
| GHOST-RECEIPTS | NOT_STARTED |
| GHOST-STORIES | NOT_STARTED |
| GHOST-ACTIVITY | NOT_STARTED |
| GHOST-SEND | NOT_STARTED |
| CUSTOM-PREMIUM | NOT_STARTED |
| CUSTOM-ADS | NOT_STARTED |
| RESTRICTED-MEDIA | NOT_STARTED |
| PUSH-EMPTY | NOT_STARTED |
| FILTERS | EXCLUDED |

See [FEATURE_INVENTORY.md](FEATURE_INVENTORY.md) for scope and the unresolved audit. Add individual rows as compound entries are decomposed.

## Code audit (2026-11-30)

Reference: `b2dfec76ec9d1480c0ce23cfc979bd2b147cbd7e`. The fork-specific source and its integration points were compared with KyoGram. This is a partial audit, not proof that every reference feature has been inventoried.

- **Observed presence — IN_PROGRESS:** KyoGram stores per-account observations in Postbox and displays them in the chat title. Explicit online status updates and Telegram's recent-activity online indication are considered; a cached value is used only for hidden/unknown exact status. Observations depend on events delivered to the client, and group participants are eligible only after a qualifying message associates them with an existing chat. Runtime verification of the latest correction is pending.
- **Read date — IN_PROGRESS:** KyoGram caches an exact private-chat per-message date after Telegram returns it in message read statistics, and attempts to reuse that date after a later request fails. It does not record dates for messages whose details were never queried, cache group readers, clear individual records on message deletion, or prove offline fallback when a request remains pending. It is not feature parity with the reference.
- **Deleted messages and edits — NOT_STARTED:** Retention, edit-history capture, local edits, archive browsing, deletion semantics, media quotas and archive import/export exist in reference sources; no equivalent fork implementation was found in KyoGram's audited paths.
- **Ghost mode — IN_PROGRESS:** `KyoPrivacySettings`, `KyoPrivacySettingsController`, `KyoLocalReadDisplay`, `ManagedLocalInputActivities`, `ApplyUpdateMessage`, and `ChatHistoryListNode` implement Ghost Mode, per-peer private-chat exceptions, activity suppression, silent send, manual read-through-here, reply-triggered read, and local unread projection. Story view suppression, scheduling, and full device parity against the reference remain unverified.
- **Other reference features — NOT_STARTED:** Protected content forwarding, view-once handling, local premium appearance, sponsored content settings, account limit/selector behavior and empty-push handling have no demonstrated equivalent in the audited KyoGram paths. Ordinary Telegram functionality is not evidence of parity.
- **Filters — EXCLUDED:** AyuGram's extra chat/message/content filters remain excluded by request. Telegram's own filters and folders remain in scope as existing functionality.
- **Existing KyoGram features:** Background notifications and replies, navigation hiding, bottom folders, story swipe control, translation, Apple speech and shared/limited storage have implementations. Their complete regression and device verification have not been established by this audit; an installed build alone is not proof. Apple speech previously failed alongside system dictation on the user's device.

## Known review limitations

Settings and extracted feature copy are now localized across all 17 packaged `.lproj/KyoGram.strings` tables (401/401 settings keys and 143/143 other extracted keys), though full accessibility/layout verification on device remains pending. Observation and read-date storage have not been tested for account removal, message deletion, malformed persisted values, long histories, network loss or concurrent events. No claim is made that the reference's full tree, all changed call sites, actual device layout, or behavior across multiple accounts have been exhaustively verified.

## Existing KyoGram code review

- Background notifications consume each account's `notificationMessages`, check background state, notification settings, read counters and app lock, and schedule local notifications; delivery after suspension remains controlled by iOS. Threaded-message read checks, APNs overlap, long-term deduplication and locked previews require targeted regression tests.
- Bottom navigation, folder placement and the story-camera swipe have direct integrations in `ChatListController` / `ChatListControllerNode`; their appearance and gesture combinations need device verification, especially after switching settings, searching and editing.
- Translation dispatches through existing Telegram interfaces. Actual behavior for Google, Telegram and system translation, unsupported languages, long text and formatting has not been fully verified.
- Voice transcription uses Apple's Speech framework and selected Telegram language. The previous device report and failed system dictation show an iOS-service failure; code inspection does not prove that disabling on-device preference forces cloud recognition. Offline/network behavior, language selection and long recordings need device tests.
- The original read-date cache is limited to exact server responses requested for individual private messages, and no deletion cleanup is connected. This is a known privacy and parity gap; the setting description must not imply automatic comprehensive collection.
