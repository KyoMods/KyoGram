# Device touch sounds

AstroGram Settings → Touch Sounds is off by default. Choose Soft Click or
Low Tap, then use Preview Selected Sound. The same sound confirms successful
device-only text-size and favorite-reaction choices. It does not accompany
message sending, received content, gestures, typing, or any separate haptic.

Both tones are synthesized locally as short linear PCM WAV files, registered
as UI sounds using Apple's
[System Sound Services](https://developer.apple.com/documentation/AudioToolbox/AudioServicesPlaySystemSound%28_%3A%29)
with [the UI-sound preference honored](https://developer.apple.com/documentation/audiotoolbox/kaudioservicespropertyisuisound).
This never configures or activates the app's audio session. The player also
skips when the app or account is not active and unlocked, the managed audio session
(including CallKit) or other audio is active, or the route is not the built-in
speaker. Enabling or previewing a sound requests no permissions.

Device verification: check preview and saving a chat setting with the ringer
on; repeat with Silent Mode, while recording or playing a voice note, with
headphones connected, and after switching accounts. Record physical playback
and Silent Mode behavior separately from PCM-format validation.
