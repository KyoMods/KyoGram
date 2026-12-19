# Profile Wall

An ordinary user profile with a supported public personal broadcast shows its
existing Telegram channel preview under **Profile Wall**. The preview and the
**View Channel** row both open that exact channel using Telegram's existing
profile navigation callback. Opening the channel is how you browse older posts;
the profile uses the original preview (newest message or album), not a new
timeline. The wall is not a guestbook, and the feature neither creates nor links
channels. Use Telegram's normal profile settings to link or unlink a channel.

No extra subscription, post query, external service, or new local storage is
added. The linked channel's existing rights apply, including on an explicit
tap. Profiles without a personal channel, bots, deleted users, groups,
restricted/protected/private channels, and a kicked viewer do not gain any
wall affordance; where Telegram already has a card it remains unchanged.

## iOS smoke check

1. Use a normal profile with a linked public broadcast and recent posts: verify
   the existing latest post/album remains, the title and **View Channel** row
   appear, and both tap targets open the same linked channel (not the profile
   DM) and return to the profile on Back. Repeat as a non-member.
2. With VoiceOver enabled, confirm the header and action are separately
   reachable. Check the Russian title for a Russian app localization.
3. Unlink the personal channel via the native setting and verify the card is
   gone after refresh. A private, protected, or restricted channel should not
   gain a wall label or action. Ensure the native channel settings, other
   profile actions, and discussion/forum links are unchanged.
