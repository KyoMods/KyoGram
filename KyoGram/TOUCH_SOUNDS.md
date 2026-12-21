# Device touch sounds

KyoGram Settings → Touch Sounds is off by default. Choose Soft Click or
Low Tap to hear it immediately, or use Preview Selected Sound. Direct taps on a
chat row in either chat-list implementation, KyoGram settings categories and
their main options also play the selected sound, as do local text-size and
favorite-reaction choices. Incoming content, notification-driven navigation,
scrolling, typing and sending messages don't trigger a click. Rapid taps are
throttled and stale callbacks do not replay clicks later.

Both tones are synthesized locally as short linear PCM WAV files, registered
as UI sounds using Apple's
[System Sound Services](https://developer.apple.com/documentation/AudioToolbox/AudioServicesPlaySystemSound%28_%3A%29)
with [the UI-sound preference honored](https://developer.apple.com/documentation/audiotoolbox/kaudioservicespropertyisuisound).
This never configures or activates the app's audio session. The player also
skips when the app or account is not active and unlocked, the managed audio session
(including CallKit) or other audio is active, or the route is not the built-in
speaker. Enabling or previewing a sound requests no permissions.

Preview now explains when active audio, output routing, or the inactive account
prevents an attempt. A sound accepted by System Sound Services is reported as
submitted, not as audible: iOS can still honor Silent Mode or sound volume.

Device verification: select a sound, open a settings section and tap a chat in
both chat lists with the ringer on; repeat with Silent Mode, while recording or playing a voice note, with
headphones connected, and after switching accounts. Record physical playback
and Silent Mode behavior separately from PCM-format validation.
