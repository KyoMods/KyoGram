# Local message archives

- **One message:** open the menu of an eligible message you wrote and choose **Export My Text as ZIP…**.
- **Several messages:** in an ordinary private chat, use Telegram’s message selection to choose 2–20 eligible messages you wrote. Tap the selection toolbar’s **Share** button and choose **Export My Selected Text as ZIP…**. **Share Normally** still opens Telegram’s existing sharing flow.
- **Choose Save Location** opens the iOS file picker. AstroGram itself does not send anything to Telegram. If you choose a cloud Files provider, that provider manages the copy.
- **Open Local Archive Preview** in AstroGram Settings reads an AstroGram-produced message ZIP or UTF-8 TXT up to 64 KiB of text. It opens a local preview only; it does not restore messages, post a transcript, attach media, or sync an archive to a chat.

An export contains just the selected text and original send times, in message order. It reads no additional history and does not download anything. The feature is limited to plaintext messages authored by the current account in one accessible private cloud chat. Bots, groups, channels, secret chats, forwards, media, protected or restricted content, and disappearing messages are excluded. Export stops without a file if any selected message or revision is missing or changed, the cached chat state cannot confirm eligibility, or the combined text exceeds the limit. The regular sharing flow retains its own rules.

The ZIP has a single fixed member. The local preview does not extract files to disk and will not open arbitrary ZIP files, compressed entries, multi-file archives, or restore exports from other messenger formats. It does not interpret plain text as sender/recipient identity or timestamps from another service.

The Files picker holds a temporary protected copy until it finishes. If
AstroGram closes unexpectedly, the first eligible export in a later launch
reclaims only verifiably marked files in the dedicated AstroGram export
folder. It skips unrelated entries, symbolic links, exports in a live process,
and older unmarked files outside that folder. This is separate from any
copy you saved through Files.

### Text excerpts (PNG, HTML, JSON)

The same verified selection and native save flow also offers PNG, passive
HTML, and Telegram Desktop-style JSON for up to 10 messages and 12 KiB of
plain text. PNG dimensions are bounded; the export fails instead of cropping.
The files do not include account/chat identities, original message identifiers,
authorship metadata, rich formatting, attachments, or content from other users.
JSON is a text excerpt, not a full Telegram Desktop chat export or import.

### Deletions initiated on this device

With Local Message History already enabled, the viewer separates previously
visible ordinary text that you authored and deleted from this device. The
existing delete and Undo behavior is unchanged. The archive only records an
exact previously visible snapshot after the existing removal took effect in the
local chat database, not that remote deletion was acknowledged. It does not
query server history or cover older, other-device, protected, or secret messages.

### Device-only chat pins

In All Chats, long-press an eligible normal chat and choose “Pin on This
Device”. Up to 32 device pins are ordered most recent first, below synchronized
Telegram pins and above ordinary chats. No server pin or pin limit changes.
Individual pins and all local pins can be removed from the same context
menu. A local pin for an archived, inaccessible, or no-longer-eligible chat is
not shown; logout clears the account’s local references.
