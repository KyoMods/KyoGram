# Feature behavior research

Reference: Swiftgram/Telegram-iOS commit b460f1d8948e725331b34981cc2a563aeeae97fd. This document describes reference behavior and integration constraints; device validation is tracked separately. No Swiftgram source is copied into AstroGram.

## Hidden bottom navigation

- The setting is off by default. When enabled, the main chat list hides the bottom tab bar and exposes access to Settings in its top navigation. Its account-selection context action remains available there.
- The bar returns temporarily while selecting or editing chats, then hides again. Search, navigation, layout insets, non-chat screens, and returning from Settings must remain usable.
- This AstroGram revision already has Telegram's tab-bar visibility API. Its header and account switching must be integrated explicitly; hiding the bar alone is insufficient.

## Folders at the bottom

- A separate switch controls placement. Folder ordering, selected folder, badges, contextual actions, and premium folder limits remain Telegram's original behavior.
- Swiftgram observes Telegram's existing experimental setting and places the existing folder component near the bottom; its contextual menu opens away from the edge. It accounts for the safe area, bottom navigation, editing toolbar, and search.
- AstroGram's upstream retains the preference but currently fixes the folder placement to the top. Supporting the switch requires connecting its state and layout rather than only exposing the preference.

## Voice transcription

- The user chooses Telegram or Apple speech recognition. Apple mode operates on the chosen voice message, requests system speech permission when needed, and uses the device's supported language and availability. Failure or denial must not send a request to another provider silently.
- This Telegram revision already contains an Apple Speech transcription pipeline, but visibility, trial cooldown and subscription prompts are coupled to the server-based path. Apple mode needs to be independent without changing Telegram's server behavior. Video notes use a distinct path and need separate validation.
- On-device availability is language-dependent. Apple may receive selected audio for recognition when its service uses the network.

## Message translation

- The user chooses Telegram, Google or the system provider and invokes translation explicitly. Preserve the original text, target language, message entities where supported, and report failures instead of substituting an unrelated provider.
- Swiftgram exposes these providers and uses an ephemeral network session for Google. Google and Telegram modes send the selected text to the corresponding service; system translation is subject to iOS language availability.
- This Telegram revision includes server translation, an alternative Google request, and an iOS system translation screen. Integration must retain their existing supported behavior and avoid inventing a separate translation framework.

## Story camera swipe

- The chat list normally opens the story camera when the user swipes right from the first folder and the camera is available. The switch defaults to off and prevents only this gesture.
- Swiping between folders remains available, and the existing story camera button still opens the camera. Active calls and other original Telegram restrictions remain unchanged.
- Swiftgram checks this preference both when accepting the horizontal gesture and when deciding whether the gesture may open the camera. AstroGram applies the same behavioral rules using its own local preference.

## Review of AstroGram integration

- The extra header button previously changed the navigation bar's general right inset. That inset also controls search and stories, so it must remain the system safe-area inset. Space for the extra button is now reserved only for header buttons and title content; the standalone button uses the original header margins.
- Story camera availability still follows Telegram's account, active-call and first-folder checks. The preference changes only whether a rightward camera gesture is accepted. Switching folders remains independent.
- Apple speech language now follows Telegram's selected language as a fallback. Swiftgram additionally predicts the chat language; AstroGram does not yet implement that prediction. Recognition remains dependent on Apple's service and installed language resources.
- iOS translation uses Telegram's existing Apple translation service in its translation screen. Language availability and first-use downloads remain controlled by iOS.
