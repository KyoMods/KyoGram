# KyoGram feature test inventory

Generated with `python3 KyoGram/Tests/feature_inventory.py` (stdout); use
`--check` to detect drift. Rows are configuration families, choices and
navigation points, **not counts of working features**. The referenced Bazel
targets are related suites (`//KyoGram/Tests:`); their presence does not mean
every choice was exercised, a test ran, or the real screen rendered correctly.
No run status is inferred from checking this file.

| Family / source | Declared settings, choices or routes | End-to-end environment | Related suites (partial) |
| --- | --- | --- | --- |
| [AstroAppearancePalettePreset](../../KyoGram/AstroSettings/AstroAppearancePreferences.swift) | `native`, `harbor`, `meadow`, `graphite`, `ember`, `iMessage`, `chatGPT` | Signed-in simulator; appropriate chat/content | `AstroAppearanceProfilesTests`, `AstroDetailedThemeTests` |
| [AstroAppearanceAccent](../../KyoGram/AstroSettings/AstroAppearancePreferences.swift) | `preset`, `blue`, `teal`, `violet`, `amber` | Signed-in simulator; appropriate chat/content | `AstroAppearanceProfilesTests`, `AstroDetailedThemeTests` |
| [AstroAppearanceBubbleShape](../../KyoGram/AstroSettings/AstroAppearancePreferences.swift) | `preset`, `rounded`, `compact`, `balanced` | Signed-in simulator; appropriate chat/content | `AstroAppearanceProfilesTests`, `AstroDetailedThemeTests` |
| [AstroAppearanceSenderColors](../../KyoGram/AstroSettings/AstroAppearancePreferences.swift) | `theme`, `soft`, `neutral` | Signed-in simulator; appropriate chat/content | `AstroAppearanceProfilesTests`, `AstroDetailedThemeTests` |
| [AstroAppearanceProfile](../../KyoGram/AstroSettings/AstroAppearancePreferences.swift) | `standard`, `work`, `home`, `night` | Signed-in simulator; appropriate chat/content | `AstroAppearanceProfilesTests`, `AstroDetailedThemeTests` |
| [AstroChatEffect](../../KyoGram/AstroSettings/AstroChatEffectsPreferences.swift) | `bubbleGlow`, `hideDeleteParticles`, `sendLandingPulse`, `risingMessageText`, `typingWave`, `authorMiniAvatar`, `wallpaperGlow`, `winterWallpaper`, `messageGlassTint` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests`, `AstroWallpaperEffectLayoutTests` |
| [AstroInlineButtonGlass](../../KyoGram/AstroSettings/AstroChatEffectsPreferences.swift) | `stock`, `system`, `tinted` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroChatListOption](../../KyoGram/AstroSettings/AstroChatListPreferences.swift) | `hideAllChatsTab`, `compactFolderTitles`, `rememberFolder`, `compactRows`, `compactPreview`, `disableSwipes`, `hideDeleteSwipe`, `hideStoryStrip`, `confirmOpeningStory`, `searchClockAndWeek`, `readingRows` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroChatOption](../../KyoGram/AstroSettings/AstroChatOptions.swift) | `fadeDeletedHistory`, `repeatTextInComposer`, `confirmStickers`, `confirmGIFs`, `hideGreetingSticker`, `hideSponsoredMessages`, `doubleTapToEditOwnText`, `hideReactionChips`, `hideRecordingButton`, `hideSendAsButton`, `wideChannelPosts`, `hideSubscriberChannelButton`, `disableNextChannel`, `disableNextTopic`, `timestampSeconds`, `hideStickerTimes`, `defaultEmojiTab`, `unicodeEmojiFirst`, `exactViewCounts`, `pollResultPreview` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroMessageMenuOption](../../KyoGram/AstroSettings/AstroChatOptions.swift) | `hideReply`, `hidePins`, `hideReport`, `hideAuthorBlock`, `hideSaveToFiles`, `hideThread`, `showLimitedJSON` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroMessageSwipeChoice](../../KyoGram/AstroSettings/AstroChatOptions.swift) | `reply`, `off`, `select`, `menu`, `reaction` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroStickerSize](../../KyoGram/AstroSettings/AstroChatOptions.swift) | `compact`, `regular`, `large` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroSavedForwardOptions](../../KyoGram/AstroSettings/AstroChatOptions.swift) | `keepNamesAndCaptions`, `hideNames`, `hideNamesAndCaptions` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroChatTextScale](../../KyoGram/AstroSettings/AstroChatTextScale.swift) | `inherit`, `smaller`, `larger` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroSmartFolder](../../KyoGram/AstroSettings/AstroLocalFolders.swift) | `unreadPrivate`, `mentions`, `awaitingReply` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroRoundCamera](../../KyoGram/AstroSettings/AstroMediaSettings.swift) | `front`, `back`, `lastUsed`, `ask` | iPhone + test account | `AstroSettingsTests` |
| [AstroStoryCamera](../../KyoGram/AstroSettings/AstroMediaSettings.swift) | `lastUsed`, `front`, `back` | iPhone + test account | `AstroSettingsTests` |
| [AstroRoundBitrate](../../KyoGram/AstroSettings/AstroMediaSettings.swift) | `compact`, `standard`, `high` | iPhone + test account | `AstroSettingsTests` |
| [AstroCapturedPhotoJPEG](../../KyoGram/AstroSettings/AstroMediaSettings.swift) | `compact`, `standard`, `maximum` | iPhone + test account | `AstroSettingsTests` |
| [AstroChatVideoProfile](../../KyoGram/AstroSettings/AstroMediaSettings.swift) | `automatic`, `hd30`, `hd60`, `fullHD30`, `fullHD60` | iPhone + test account | `AstroSettingsTests` |
| [AstroOutgoingPhotoSize](../../KyoGram/AstroSettings/AstroMediaSettings.swift) | `standard`, `compact`, `detail` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests`, `AstroPhotoCompressionTests` |
| [AstroOutgoingPhotoQuality](../../KyoGram/AstroSettings/AstroMediaSettings.swift) | `standard`, `compact`, `detail` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests`, `AstroPhotoCompressionTests` |
| [AstroPowerOption](../../KyoGram/AstroSettings/AstroPowerPreferences.swift) | `cap60`, `thermalAdaptation`, `pauseBackgroundPreviewLoading`, `protectAtCriticalHeat` | iPhone + test account | `AstroSettingsTests` |
| [AstroPreviewCleanupInterval](../../KyoGram/AstroSettings/AstroPreviewCachePreferences.swift) | `off`, `weekly`, `monthly` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroPreviewCleanupCategory](../../KyoGram/AstroSettings/AstroPreviewCachePreferences.swift) | `videoFirstFrames`, `stickerFirstFrames` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroProfileOption](../../KyoGram/AstroSettings/AstroProfilePreferences.swift) | `peerId`, `photoDataCenter`, `creationDate`, `registrationDate`, `mutualContact` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [AstroProfileDecoration](../../KyoGram/AstroSettings/AstroProfilePreferences.swift) | `statusGlass`, `giftGlass`, `avatarRing`, `floatingBubbles`, `cardLayout` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests`, `AstroProfileEmojiStatusGlassTests`, `AstroProfileCardLayoutTests` |
| [AstroTranslationProvider](../../KyoGram/AstroSettings/AstroSettings.swift) | `telegram`, `google`, `system` | Signed-in simulator + device cases below | `AstroSettingsTests` |
| [AstroTouchSoundChoice](../../KyoGram/AstroSettings/AstroTouchSounds.swift) | `off`, `softClick`, `lowTap` | iPhone + test account | `AstroSettingsTests` |
| [SettingsEntry](../../KyoGram/AstroSettingsUI/AstroSettingsIndex.swift) | `background`, `extended`, `localTranscription`, `foldersAtBottom`, `hideTabBar`, `disableStorySwipe`, `observedActivity`, `readDates`, `activityPrivacy`, `chatOption`, `localHistory`, `localHistoryLink`, `quickRepliesLink`, `stickerSize`, `localArchivePreview`, `messageMenuOption`, `localSendActivity`, `messageSwipeChoice`, `translation`, `mediaSettings`, `chatListPreferences`, `profilePreferences`, `powerPreferences`, `botNotice`, `classicAppearance`, `disableNativeGlass`, `showStoryRepost`, `localFolders`, `previewCache`, `chatEffects`, `touchSounds`, `appearancePresets`, `localAppearanceThemes` | Signed-in simulator + device cases below | `AstroSettingsDiscoveryTests`, `AstroSettingsTests` |
| [MediaSettingsEntry](../../KyoGram/AstroSettingsUI/AstroMediaSettingsController.swift) | `round`, `preserveRoundZoom`, `roundBuiltInMicrophone`, `ultraWideRoundCamera`, `story`, `voiceBuiltInMicrophone`, `splitTranscription`, `offlineVoiceQueue`, `galleryCamera`, `galleryLiveCamera`, `galleryPhotoHD`, `attachmentPhotoHD`, `attachmentPhotoJPEG`, `outgoingPhotoSize`, `outgoingPhotoQuality`, `chatVideoProfile`, `roundBitrate`, `bottomVideoControls`, `combineGalleryMedia`, `fullScreenMusic`, `quickTranslation`, `higherVideoQuality`, `confirmCall` | Signed-in simulator + device cases below | `AstroSettingsTests`, `AstroPhotoCompressionTests` |
| [DevEntry](../../KyoGram/AstroSettingsUI/AstroSettingsController.swift) | `standalone`, `shared` | iPhone + test account | `AstroSettingsTests` |
| [ProfilePreferenceEntry](../../KyoGram/AstroSettingsUI/AstroProfilePreferencesController.swift) | `option`, `alias`, `decoration` | Signed-in simulator; appropriate chat/content | `AstroProfileCardLayoutTests` |
| [LocalSendActivityEntry](../../KyoGram/AstroSettingsUI/AstroLocalSendActivityController.swift) | `consent`, `clear` | Signed-in simulator; appropriate chat/content | `AstroLocalSendDaysTests` |
| [TouchSoundEntry](../../KyoGram/AstroSettingsUI/AstroTouchSoundController.swift) | `choice`, `preview` | iPhone + test account | `AstroSettingsTests` |
| [AppearanceChoice](../../KyoGram/AstroSettingsUI/AstroAppearancePreferencesController.swift) | `profile`, `preset`, `accent`, `bubbles`, `senders`, `reset` | Signed-in simulator; appropriate chat/content | `AstroAppearanceProfilesTests` |
| [PreviewCleanupEntry](../../KyoGram/AstroSettingsUI/AstroPreviewCachePreferencesController.swift) | `interval`, `category` | Signed-in simulator; appropriate chat/content | `AstroSettingsTests` |
| [Privacy settings](../../KyoGram/AstroSettingsUI/AstroPrivacySettingsController.swift) | `GhostMode`, `HideTypingIndicator`, `HideRecordingIndicator`, `HideUploadIndicator`, `KeepPrivateChatsUnreadByDefault`, `ConfirmMarkReadThroughHere`, `SendWithoutSoundInGhostMode`, `AlwaysSendWithoutSound`, `HideMyNumberInSettings`, `HideAccountNameInNewNotifications`, `MarkPrivateChatsReadAfterReplying`, `WarnBeforeHttpLinksAndMini`, `editStopWords`, `SavePrivateChatStopWords`, `PrivacySettings_LastSeen` | Signed-in simulator + device cases below | `AstroPrivacySettingsTests`, `AstroNotificationPrivacyTests` |

## Execute through the user's entry point

* **Host XCTest:** `python3 KyoGram/Tests/run_portable_settings_tests.py` runs
  the portable product sources and existing UI-model/policy suites from this
  checkout. Pass `--swift /path/to/swift` when Swift is not on PATH. It is not
  the UIKit simulator, build, storage or account test suite.

* **No login:** run the UIKit component targets in the visual workflow for
  bubble glow and glass, inline buttons and text transitions. These use
  production UI components, not the settings-to-chat path. Host geometry,
  formatting, search, persistence and policy tests likewise cannot prove pixels.
* **Signed-in simulator:** open Telegram Settings → KyoGram and use the real
  row, return to its target screen, compare off/on/off with the same content,
  reopen and confirm persistence. Check both day/night; for motion record
  frames. Use an isolated test account, a direct chat with incoming/outgoing
  messages, a group with several authors, and a subscribed channel with posts,
  an actual sponsored card, an inline keyboard and a poll with visible results.
  Use an empty and a populated chat, gifts/status where required, two accounts
  for cross-account navigation; otherwise report **missing fixture**, not pass.
* **Device:** validate microphones, cameras/lenses/frame rates, silent switch,
  lock/unlock, APNs and background audio/live activity, thermal/refresh limits,
  on-device Speech dictionaries and real biometric/keychain behavior. Simulated
  settings/policies are not proof those services work on the phone.
* **Other entry points:** chat long-press for quick replies and per-chat
  settings; chat list context menu for notes and reminders; Files sheet for
  theme/archive import/export; local folders for create, lock, open/back and
  remove; profile for names, glass, rings and gifts. They require content;
  some surfaces are actions, not enum-backed switches. This inventory does not
  enumerate stock Telegram or claim every runtime path.
* Record commit, runtime, content preconditions and observed result for each
  executed case; no account or credential data in traces. See
  [chat effects acceptance](ChatEffectsDeviceSmoke.md) for visual oracles.
