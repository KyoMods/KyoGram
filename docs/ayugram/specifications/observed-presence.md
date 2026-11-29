# Observed activity when exact presence is unavailable

Status: specification in progress. This is not implemented or verified.

For users present in the account's chats, show a locally observed activity time only when Telegram does not provide a precise last-seen time. Prefix the formatted time with `~` to distinguish an observation from an exact server value. If the precise server time becomes available, show Telegram's normal presence and do not substitute the observed value. If no qualifying activity has been observed, preserve Telegram's original status; never invent a timestamp.

Use only activity already available to the client. A timestamp records an observed event, not the user's actual login or exact time they went offline. Do not infer that hidden users have been offline since that time. Do not generate extra polling or network requests to collect it.

Store observations separately per Telegram account and associate them with the observed user. Persist across restarts while enabled; an explicit user choice to disable the feature must persist. The default when no setting exists is enabled. Respect account data cleanup and retain Telegram's own display behavior whenever the feature is disabled.

Before implementation, establish precisely which existing events contain trustworthy timestamps, how to test membership in the account's chats without excluding legitimate group participants or including unrelated peers, where account-scoped data belongs, how observations are removed on account deletion, and how the presentation layer formats approximate timestamps in each locale. Do not equate a read receipt's arrival time with its actual read time.

Validation must cover unknown and hidden presence, visible exact presence, online status, missing and stale observations, account isolation, persistence, disabled state, chat membership changes, event ordering, time zones and cleanup. Physical-device verification remains required.

## Source audit

In AstroGram's `AccountStateManagementUtils.swift`, Telegram gathers activity timestamps from non-automatic incoming messages in the upper history block and from outgoing-read updates when an update supplies a timestamp. The author of a group message can be a user without a separate private dialog, so checking only whether that user has a private chat-list entry would incorrectly exclude users in group chats. The originating chat must be checked while processing the event; the aggregated `peerActivityTimestamps` dictionary alone does not preserve that chat association. Its current use in `UpdatePeers.swift` updates presence inside Postbox, but the independently persisted observation and `~` presentation do not yet exist.
