# Chat effects: device acceptance

A green device-IPA build does **not** run these cases. Record the tested IPA's
commit, iOS version, chat type, wallpaper, accessibility and power settings.
Use a disposable conversation with two accounts; do not capture real chat
content. Run the same A/B sequence on the old and candidate builds.

Start with ordinary bubbles, a dark solid wallpaper, Reduce Motion, Reduce
Transparency, Increase Contrast and Low Power Mode off. Disable the effects,
send one short text in each direction and record the baseline. Enable each
feature **alone** in KyoGram settings for the account showing the chat, then
return to that same chat without terminating the app.

| Case | Action | Observable pass condition |
| --- | --- | --- |
| New text | While viewing the newest messages, have the other account send a unique short text, then a multiline one. Record the screen before delivery; step through the video. | On each genuinely new incoming message the text passes through a visibly intermediate opacity or position before settling; it does not just pop in. Old text does not replay when scrolling out/back, paging older messages, returning from the background or rotating. An already-loaded empty chat shows its first incoming text, even when automatically landing at the newest edge after an earlier jump there. Edits and read acknowledgements do not replay arrival. Outgoing composer transitions do not double-animate. Turning the option off restores stock appearance. |
| Composer text | Enable smooth text, type ordinary letters one by one in the normal and rich-text composer, then disable it. Repeat with Russian and emoji, moving the caret, deleting, pasting, autocorrection, selection, and IME. | Eligible newly typed glyphs visibly fade or rise without delaying the real text, moving the caret, flashing the entire field or replaying existing letters; editing, composition, formatting, and sending remain native. No typing animation with Reduce Motion or VoiceOver. |
| Bubble glow | Compare a short incoming/outgoing bubble, then two consecutive bubbles from one sender. **Send a fresh message from the composer and stay in the chat until the send transition finishes.** Toggle glow off/on without changing the wallpaper. | A halo follows the outside contour on **both** sides, including rounded ends of grouped bubbles. The just-sent bubble restores its halo without re-entering the chat, scrolling or waiting for another layout. Text and transparent padding remain readable. Switching it off removes the halo from the already-visible messages; scrolling/reuse does not transfer it to unrelated rows. |
| Winter | In a chat with space around bubbles and a pinned header, enable the winter option. Repeat on a populated chat, and on a gradient and a photo wallpaper. Open/close keyboard; rotate; leave and return. | A garland is visible below the header and snow moves with the app active. Both stay aligned with the visible chat and do not cover the title, composer or keyboard. Links, media, scrolling and message long-press still work. Switch off: no residual bulbs or flakes, including after reuse. |
| Accessibility and energy | Repeat with Reduce Motion on; separately enable Low Power Mode. Background, resume and toggle the winter option off/on. | No moving flakes when motion should be suppressed. In a pinned chat with the keyboard open, stationary flakes remain visible near both edges of even a narrow strip. Opening/closing the keyboard clips the same field without shifting the flakes. Returning to normal resumes one effect, not several superposed copies. Text remains legible. |
| Typing indicator | In a visible chat, have the other account keep typing. Toggle the wave setting from a separate settings entry where available, or toggle Reduce Motion without leaving the chat; do not make the other account stop and restart typing. | The existing dots switch style immediately, remain still with Reduce Motion or VoiceOver, and go back to the selected style when those modes are disabled. The setting does not affect the typing text, sender, or other activity icons. |
| Account isolation | Switch to a second account with all four effects off, then back. | A's switches do not alter B. Returning to A restores A’s choices without requiring a fresh launch. |

When reporting results, separate *built*, *unit tested*, and *visually confirmed
on device*. Annotate any untested wallpaper, accessibility mode or list backend.

## Glass and appearance: test the actual screens

Record each row as **pass / fail / no matching content / not run**. Use the same
viewport, text, wallpaper and lighting for the two captures. First test on a
patterned wallpaper so a blur is distinguishable from a flat tint; then repeat
on a solid wallpaper. Screenshots of the settings preview are not evidence.

| Screen under test | A/B action | Pass condition / control |
| --- | --- | --- |
| Native message bubbles | On the same incoming and outgoing plain text, switch message glass off → on → off. Repeat after changing bubble grouping, selecting a message, and scrolling reused cells into view. | Material and tint follow the actual rounded silhouette/tail; no rectangular blur, duplicate fill, lost selection highlight, or residue on a subsequent photo/sticker cell. Text and taps remain usable. |
| Chat chrome and local themes | In the native chat, compare stock, iMessage and ChatGPT; repeat with bubble mode **off**. Then choose an explicit per-chat theme. | In bubble-free mode, compare navigation/composer to stock, not an absent bubble. Text stays readable; an explicit per-chat theme keeps priority. |
| Bot keyboard and rich buttons | Compare stock, glass and tinted on both a plain inline keyboard below a bot message and a rich button embedded in message content. Repeat with bubble mode off. Tap a harmless copy button. | Plain buttons change surface, label stays readable and action fires once. Coloured, disabled and restricted-action controls keep their native appearance/semantics. No transactions or authorizations are needed. Scrolling and switching back to stock leave only one background. |
| Alternative profile card | Open the same eligible portrait profile in each available header implementation. Toggle the card, collapse/expand, rotate, return to portrait. | The identity area changes without duplicating names or covering actions. On constrained layouts the native header is acceptable; record which header was visible. |
| Gifts and emoji status | Compare the gift switch on an actual profile gift tile; compare the status switch on an existing ordinary emoji status. If available, check a collectible status separately. | Gift glass and ordinary status glass are independently controlled; collectible status uses gift glass. Labels, original artwork and hit targets remain. A profile without gifts/status must not gain invented content; record a missing fixture as such. |
| Wallpaper glow | With winter off, compare wallpaper glow off/on on dark solid, multistop gradient, then photo. Repeat after scrolling and returning from background; separately enable Reduce Motion. | A glow is distinguishable from off on the actual background, not only in a thumbnail. It does not dim message text or intercept scrolling. When motion is limited, note whether the glow is still or absent; remove the limit without closing the chat and check that motion continues from the same place without jumping back to the start. |
| KyoGram settings search | In dark mode with no query, start a screen recording, tap search and then cancel. Repeat mid-transition and in an RTL locale. | The same loupe moves from centered placeholder to leading edge and back without teleporting; the query, clear button and section icons stay visible. Reduce Motion should not be judged against the animation case. |

For opt-in glass, repeat on a second account with that switch off, then with
Reduce Transparency and Increase Contrast toggled separately on the first
account: preserve native/accessibility fallbacks and working controls. Compare
off/on/off rather than expecting an unstyled screenshot where Telegram already
uses a native material. No device result is implied by inclusion of this matrix.


## Send, delete, and group sender rows

In a real chat, open KyoGram's chat-effects settings and compare off → on → off,
using the same messages in both native list backends where available. Record
these independently from the glass and new-incoming-text cases above.

- **Send from the composer:** send one short line and one long reply with the
  KyoGram landing pulse off and on. If the debug spring is enabled, repeat
  with it off. A screen recording should show one continuous flight with no
  abrupt trailing-edge snap or second full-bubble bounce. Reduce Motion must
  suppress the optional landing pulse.
- **Delete a message:** long-press and delete the top of two neighboring
  messages with _Turn Off Deletion Particles_ on. Repeat while the list is
  settling from a scroll. The deleted message must not reappear over the next
  row while it closes the gap. Turn particles back on: particles may show
  below the live rows, but never a duplicate intact message. Delete just one
  member of an album and verify the surviving members stay visible.
  With iOS Reduce Motion and VoiceOver **off**, leave particles enabled and
  turn on **Telegram’s own** Reduce Motion setting. Delete another message:
  the row must disappear without a dust snapshot on either list backend.
- **Mini avatars:** open a group with alternating and grouped senders, then
  its reply thread. A visible native gutter author avatar must not also
  appear by the sender name. Repeat while scrolling/collapsing runs and with
  bubbles off. Forwarded or anonymous authors must not acquire a mini avatar.


## Empty chat and channel controls

Use an empty personal chat and, separately, a chat showing a configured
business introduction. Toggle **Hide Greeting Stickers** and reopen the same
chat. The greeting card and its attribution should go away together; the
ordinary empty state remains. Existing messages and the owner's intro editor
remain usable.

Use a channel in which your account is already a member. **Hide Channel
Subscriber Bar** hides the bottom reader controls, not the count under its
name. In an unjoined channel the Join control must remain; pinned messages,
discussion threads and normal composers retain their own controls.

For **Hide Sponsored Messages**, use a channel where Telegram already shows a
labeled sponsored card. Enable the option and immediately scroll both ways:
neither the fixed card nor queued cards should appear once the history update
has settled. Disable again and confirm that stock cards may reappear when
available. A regular post written by the channel, even if it is advertising,
must remain throughout. If no labeled card is available, mark this case
**no matching content**, not pass.

## KyoGram long-press actions

- Save a phrase in KyoGram settings. In an ordinary writable chat, hold a text
  message or one item of an album. Open **Insert Saved Phrase**. **Back** should
  return to normal message actions. Reopen, select the phrase, and verify that it
  appears in the composer after the menu closes. The existing draft stays, and
  nothing is sent. Check a read-only chat and a second account as controls.
- Enable **Repeat Text in Composer** in an ordinary writable chat. Pin an
  eligible text message and compare its long-press menu in the chat and in the
  pinned-messages list. The action should append text only in the chat; neither
  draft action should appear in the pinned list or in embedded shared media.
  Returning from either viewer must leave the previous draft unchanged.
- Enable poll previews and hold the question/body and then an **option** of the
  same eligible public poll. The preview should be on the initial menu in both
  cases, and list only the known counts, including visible zero counts. Under
  the same paths check an anonymous poll, open hidden-until-close results, a
  copy-protected chat, an account with the switch off, and unavailable counts.
  There should be no preview in these cases. No vote is cast by the preview.
- Hide **Reply** and **Pin/Unpin** while those actions are present on an ordinary
  message. Open the menu again and check that they are gone; this switch does
  not add a new item and should not remove unrelated native actions.
