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
| New text | While viewing the newest messages, have the other account send a unique short text, then a multiline one. Record the screen before delivery; step through the video. | On each genuinely new incoming message the text passes through a visibly intermediate opacity or position before settling; it does not just pop in. Old text does not replay when scrolling out/back, paging older messages, returning from the background or rotating. Opening an empty, already-loaded chat and receiving its first message also works. Edits and read acknowledgements do not replay arrival. Outgoing composer transitions do not double-animate. Turning the option off restores stock appearance. |
| Bubble glow | Compare a short incoming/outgoing bubble, then two consecutive bubbles from one sender. Toggle glow off/on without changing the wallpaper. | A halo follows the outside contour on **both** sides, including rounded ends of grouped bubbles. Text and transparent padding remain readable. Switching it off removes the halo from the already-visible messages; scrolling/reuse does not transfer it to unrelated rows. |
| Winter | In a chat with space around bubbles and a pinned header, enable the winter option. Repeat on a populated chat, and on a gradient and a photo wallpaper. Open/close keyboard; rotate; leave and return. | A garland is visible below the header and snow moves with the app active. Both stay aligned with the visible chat and do not cover the title, composer or keyboard. Links, media, scrolling and message long-press still work. Switch off: no residual bulbs or flakes, including after reuse. |
| Accessibility and energy | Repeat with Reduce Motion on; separately enable Low Power Mode. Background, resume and toggle the winter option off/on. | No moving flakes when motion should be suppressed. A still winter decoration is distinguishable from the off state where the new policy allows it. Returning to normal resumes one effect, not several superposed copies. Text remains legible. |
| Account isolation | Switch to a second account with all four effects off, then back. | A's switches do not alter B. Returning to A restores A’s choices without requiring a fresh launch. |

When reporting results, separate *built*, *unit tested*, and *visually confirmed
on device*. Annotate any untested wallpaper, accessibility mode or list backend.
