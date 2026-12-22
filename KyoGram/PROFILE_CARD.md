# Alternative profile card

**KyoGram Settings → Profile Information → Alternative Profile Card** lets you
switch between the existing profile and a more spacious portrait card. It is
off by default and affects what the current account sees only. It doesn't
change the other person's profile or publish your settings.

The card uses the same avatar, name, presence, badges, buttons and profile
sections as the standard view. The circular photo straddles the top edge of a
rounded, accent-tinted identity card aligned with the profile sections. On a
colored or patterned cover the card darkens just the identity area behind the
native lettering; the cover and gifts remain in place. The card fades away
while scrolling. On Dynamic Island devices the native avatar position and
collapse mask remain unchanged. The existing Profile Wall stays below the
header; the optional floating bubbles for your own avatar remain above the card. Opening an avatar or starting to edit
the profile returns to the native presentation.

The native layout also remains in tablets and form sheets, narrow or landscape
layouts, side-strip layouts, non-user and restricted profiles, secret chats,
search, and large accessibility text. On ordinary portrait iPhone profiles,
Reduce Transparency and Increase Contrast use solid backgrounds. The card
styles the standard profile, including My Profile; it does not replace the
account Settings tab, experimental Profile v2 or bot widget pages.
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
   Contrast and Reduce Transparency should keep a legible solid card; the
   accessibility text sizes should restore the native layout.
4. Check light/dark mode, a long display name, a custom profile cover or
   protected profile, edit/search, rotation, and the smallest supported iPhone
   viewport. Colored user profiles should retain their cover and show the
   card; non-user and protected profiles should remain native. No native action
   or privacy text should move behind the card.
5. On a Dynamic Island phone, scroll My Profile until the avatar starts to blur
   into the island, then return to the top. Change the photo outline or theme
   accent without changing the photo. The next collapse should use the new
   outline, including no outline after disabling it or enabling Reduce
   Transparency. The story indicator should stay separate.
