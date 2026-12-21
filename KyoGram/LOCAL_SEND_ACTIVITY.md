# My Local Activity (features 132–133, scoped MVP)

Open **Settings → KyoGram Settings → Ghost Mode & Privacy → My Message-Sending Statistics**
and turn on **Count days when I send messages**. It starts empty and has no historical backfill.
The screen shows active days and the longest consecutive run in a rolling
window of 30 UTC days (today and the previous 29), plus the current run.
A run that ended yesterday remains current until the next UTC day is missed.
Multiple sends on a day do not make that day count more than once.
The existing Telegram acknowledgment's send date determines the UTC day;
retries, late confirmations, and changing the time zone do not move a
message to another day. The window is evaluated when the screen opens,
when the data changes, and when the app returns to the foreground.

A day is marked only when the existing local pending-send path confirms a
single ordinary outgoing text for this account in an ordinary private cloud
chat. Confirmation must arrive after opt-in. Media, forwards, quotes,
scheduled messages, deleted accounts, bots, Saved Messages, peers with unknown
cached permission/TTL state, protected or secret chats, system chats, other
devices, and server-only history do not qualify. This feature does not fetch
peer information or read chat history on its own.

The separate account Postbox stores at most 30 UTC-day numbers, not text, exact
timestamps, quantities, recipients or message IDs. New eligible days prune
the saved window. Older dates never appear in the summary even if the app has
been idle. **Clear Local Activity** resets the window and leaves tracking on;
turning the feature off removes its stored setting and days. It makes no
requests, adds no background task, and does not send or share the summary to
Telegram or anyone else.

This is a private personal streak and summary, not a per-chat or reciprocal
streak, badge, share card, annual Wrapped, or activity tracker for other people.
