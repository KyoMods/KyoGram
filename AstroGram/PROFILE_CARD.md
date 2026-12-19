# Alternative profile card

**AstroGram Settings → Profile Information → Alternative Profile Card** lets you
switch between the existing profile and a more spacious portrait card. It is
off by default and affects what the current account sees only. It doesn't
change the other person's profile or publish your settings.

The card uses the same avatar, name, presence, badges, buttons and profile
sections as the standard view. It creates more room around the avatar and
identity on ordinary iPhone profiles and fades away while scrolling. On
Dynamic Island devices only the card is added: the native positioning and
avatar collapse mask remain unchanged. The
existing Profile Wall stays below the header; the optional floating bubbles for
your own avatar remain above the card. Opening an avatar or starting to edit
the profile returns to the native presentation.

The native layout also remains in tablets and form sheets, narrow or landscape
layouts, non-user and restricted profiles, secret chats, special profile covers,
search, large accessibility text, Reduce Transparency and Increase Contrast.
The card has no extra animation loop, network requests, accessibility elements
or tap handling.

## iOS smoke check

1. Enable the card in Profile Information. Visit your ordinary profile and an
   ordinary contact. Scroll up and back down, including the first few points
   on a Dynamic Island model; the avatar must follow the unchanged native
   collapse. Then open and close the avatar.
2. With the card enabled, turn on your own floating bubbles. Verify both render,
   stories and badge buttons still open, and Profile Wall keeps its original
   preview and channel destination.
3. Enable VoiceOver: the card is decorative and must not add focus stops; all
   original avatar, name, status and action controls remain usable. Increase
   Contrast, Reduce Transparency, and the accessibility text sizes should
   restore the native layout while enabled.
4. Check light/dark mode, a long display name, a custom profile cover or
   protected profile, edit/search, rotation, and the smallest supported iPhone
   viewport. No native action or privacy text should move behind the card.
