# Persisting read information

Status: research in progress; not implemented or verified.

AyuGram records outgoing-read watermarks in its account update replay. The watermark means that messages through a particular message ID were marked read, not that they were all read at the exact instant the update reached the device. Its implementation restricts the saved read checkpoints to private user chats: group updates do not identify the reader. When the update carries no timestamp it substitutes the local clock. It stores a bounded list of checkpoints per peer in a shared JSON file and resolves a message to the first recorded watermark that covers it.

AstroGram must not represent a local arrival timestamp as an exact server read date. A record with no reliable server read date may describe an observation only if the UI distinguishes it clearly. Use Telegram's server-provided read date unchanged when it is available. Never fabricate a read date for a group participant or unsupported message type.

The setting defaults to enabled when no value exists; an explicit disabled value survives restart and upgrades. Keep records per account, delete them with the corresponding account data and provide appropriate cleanup. Preserve existing Telegram read receipts, account synchronization and message state. An observation must not alter a message or send network requests solely to create tracking information.

Before implementation, verify the provenance of each timestamp in the actual parser, exact message namespaces and secret-chat behavior, whether update replay can contain older history, the existing read-date presentation and entitlement checks, storage limits, message deletion and restart behavior. Do not infer receipt ordering from local wall-clock time.

Tests must cover exact timestamp versus missing timestamp, advancing and repeated watermarks, out-of-order updates, unrelated chats and accounts, groups, deleted messages, persistence, default and explicitly disabled settings, and cleanup. Integration and device comparisons are still required.
