# KyoGram feature test inventory

Generated with `python3 KyoGram/Tests/feature_inventory.py` (stdout); use
`--check` to detect drift. Rows are configuration families, choices and
navigation points, **not counts of working features**. The referenced Bazel
targets are related suites (`//KyoGram/Tests:`); their presence does not mean
every choice was exercised, a test ran, or the real screen rendered correctly.
No run status is inferred from checking this file.

| Family / source | Declared settings, choices or routes | End-to-end environment | Related suites (partial) |
| --- | --- | --- | --- |
| [KyoAppIcon](../../KyoGram/KyoSettings/KyoAppIcon.swift) | `classic`, `oled`, `frost`, `sunset`, `spring`, `summer`, `autumn`, `halloween`, `christmas`, `telegram` | Signed-in simulator; appropriate chat/content | `KyoAppIconSelectionTests` |
| [KyoAppearancePalettePreset](../../KyoGram/KyoSettings/KyoAppearancePreferences.swift) | `native`, `harbor`, `meadow`, `graphite`, `ember`, `iMessage`, `chatGPT` | Signed-in simulator; appropriate chat/content | `KyoAppearanceProfilesTests`, `KyoDetailedThemeTests` |
| [KyoAppearanceAccent](../../KyoGram/KyoSettings/KyoAppearancePreferences.swift) | `preset`, `blue`, `teal`, `violet`, `amber` | Signed-in simulator; appropriate chat/content | `KyoAppearanceProfilesTests`, `KyoDetailedThemeTests` |
| [KyoAppearanceBubbleShape](../../KyoGram/KyoSettings/KyoAppearancePreferences.swift) | `preset`, `rounded`, `compact`, `balanced` | Signed-in simulator; appropriate chat/content | `KyoAppearanceProfilesTests`, `KyoDetailedThemeTests` |
| [KyoAppearanceSenderColors](../../KyoGram/KyoSettings/KyoAppearancePreferences.swift) | `theme`, `soft`, `neutral` | Signed-in simulator; appropriate chat/content | `KyoAppearanceProfilesTests`, `KyoDetailedThemeTests` |
| [KyoAppearanceProfile](../../KyoGram/KyoSettings/KyoAppearancePreferences.swift) | `standard`, `work`, `home`, `night` | Signed-in simulator; appropriate chat/content | `KyoAppearanceProfilesTests`, `KyoDetailedThemeTests` |
| [KyoChatEffect](../../KyoGram/KyoSettings/KyoChatEffectsPreferences.swift) | `bubbleGlow`, `hideDeleteParticles`, `sendLandingPulse`, `risingMessageText`, `typingWave`, `authorMiniAvatar`, `wallpaperGlow`, `winterWallpaper`, `messageGlassTint` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests`, `KyoWallpaperEffectLayoutTests` |
| [KyoInlineButtonGlass](../../KyoGram/KyoSettings/KyoChatEffectsPreferences.swift) | `stock`, `system`, `tinted` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoChatListOption](../../KyoGram/KyoSettings/KyoChatListPreferences.swift) | `hideAllChatsTab`, `compactFolderTitles`, `rememberFolder`, `compactRows`, `compactPreview`, `disableSwipes`, `hideDeleteSwipe`, `hideStoryStrip`, `confirmOpeningStory`, `searchClockAndWeek`, `readingRows` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoChatOption](../../KyoGram/KyoSettings/KyoChatOptions.swift) | `fadeDeletedHistory`, `repeatTextInComposer`, `confirmStickers`, `confirmGIFs`, `hideGreetingSticker`, `hideSponsoredMessages`, `doubleTapToEditOwnText`, `hideReactionChips`, `hideRecordingButton`, `hideSendAsButton`, `wideChannelPosts`, `hideSubscriberChannelButton`, `disableNextChannel`, `disableNextTopic`, `timestampSeconds`, `hideStickerTimes`, `defaultEmojiTab`, `unicodeEmojiFirst`, `exactViewCounts`, `pollResultPreview` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoMessageMenuOption](../../KyoGram/KyoSettings/KyoChatOptions.swift) | `hideReply`, `hidePins`, `hideReport`, `hideAuthorBlock`, `hideSaveToFiles`, `hideThread`, `showLimitedJSON` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoMessageSwipeChoice](../../KyoGram/KyoSettings/KyoChatOptions.swift) | `reply`, `off`, `select`, `menu`, `reaction` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoStickerSize](../../KyoGram/KyoSettings/KyoChatOptions.swift) | `compact`, `regular`, `large` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoSavedForwardOptions](../../KyoGram/KyoSettings/KyoChatOptions.swift) | `keepNamesAndCaptions`, `hideNames`, `hideNamesAndCaptions` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoChatTextScale](../../KyoGram/KyoSettings/KyoChatTextScale.swift) | `inherit`, `smaller`, `larger` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoSmartFolder](../../KyoGram/KyoSettings/KyoLocalFolders.swift) | `unreadPrivate`, `mentions`, `awaitingReply` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoRoundCamera](../../KyoGram/KyoSettings/KyoMediaSettings.swift) | `front`, `back`, `lastUsed`, `ask` | iPhone + test account | `KyoSettingsTests` |
| [KyoStoryCamera](../../KyoGram/KyoSettings/KyoMediaSettings.swift) | `lastUsed`, `front`, `back` | iPhone + test account | `KyoSettingsTests` |
| [KyoRoundBitrate](../../KyoGram/KyoSettings/KyoMediaSettings.swift) | `compact`, `standard`, `high` | iPhone + test account | `KyoSettingsTests` |
| [KyoCapturedPhotoJPEG](../../KyoGram/KyoSettings/KyoMediaSettings.swift) | `compact`, `standard`, `maximum` | iPhone + test account | `KyoSettingsTests` |
| [KyoChatVideoProfile](../../KyoGram/KyoSettings/KyoMediaSettings.swift) | `automatic`, `hd30`, `hd60`, `fullHD30`, `fullHD60` | iPhone + test account | `KyoSettingsTests` |
| [KyoOutgoingPhotoSize](../../KyoGram/KyoSettings/KyoMediaSettings.swift) | `standard`, `compact`, `detail` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests`, `KyoPhotoCompressionTests` |
| [KyoOutgoingPhotoQuality](../../KyoGram/KyoSettings/KyoMediaSettings.swift) | `standard`, `compact`, `detail` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests`, `KyoPhotoCompressionTests` |
| [KyoPowerOption](../../KyoGram/KyoSettings/KyoPowerPreferences.swift) | `cap60`, `thermalAdaptation`, `pauseBackgroundPreviewLoading`, `protectAtCriticalHeat` | iPhone + test account | `KyoSettingsTests` |
| [KyoPreviewCleanupInterval](../../KyoGram/KyoSettings/KyoPreviewCachePreferences.swift) | `off`, `weekly`, `monthly` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoPreviewCleanupCategory](../../KyoGram/KyoSettings/KyoPreviewCachePreferences.swift) | `videoFirstFrames`, `stickerFirstFrames` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoProfileOption](../../KyoGram/KyoSettings/KyoProfilePreferences.swift) | `peerId`, `photoDataCenter`, `creationDate`, `registrationDate`, `mutualContact` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [KyoProfileDecoration](../../KyoGram/KyoSettings/KyoProfilePreferences.swift) | `statusGlass`, `giftGlass`, `avatarRing`, `floatingBubbles`, `cardLayout` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests`, `KyoProfileEmojiStatusGlassTests`, `KyoProfileCardLayoutTests` |
| [KyoTranslationProvider](../../KyoGram/KyoSettings/KyoSettings.swift) | `telegram`, `google`, `system` | Signed-in simulator + device cases below | `KyoSettingsTests` |
| [KyoTouchSoundChoice](../../KyoGram/KyoSettings/KyoTouchSounds.swift) | `off`, `softClick`, `lowTap`, `crispPop`, `warmWood`, `glassTick`, `silkDrop`, `softChime` | iPhone + test account | `KyoSettingsTests` |
| [SettingsEntry](../../KyoGram/KyoSettingsUI/KyoSettingsIndex.swift) | `background`, `extended`, `localTranscription`, `foldersAtBottom`, `hideTabBar`, `disableStorySwipe`, `observedActivity`, `readDates`, `activityPrivacy`, `chatOption`, `localHistory`, `localHistoryLink`, `quickRepliesLink`, `autoReply`, `stickerSize`, `localArchivePreview`, `messageMenuOption`, `localSendActivity`, `messageSwipeChoice`, `translation`, `mediaSettings`, `appleMusicPlayerUI`, `appleMusicLyricsEnabled`, `appleMusicLyricsWordEmulation`, `appleMusicAutoArtwork`, `keepAudioInBackground`, `fullScreenMusic`, `chatListPreferences`, `profilePreferences`, `powerPreferences`, `botNotice`, `classicAppearance`, `disableNativeGlass`, `showStoryRepost`, `localFolders`, `previewCache`, `chatEffects`, `touchSounds`, `appearancePresets`, `localAppearanceThemes`, `appIcon` | Signed-in simulator + device cases below | `KyoSettingsDiscoveryTests`, `KyoSettingsTests` |
| [MediaSettingsEntry](../../KyoGram/KyoSettingsUI/KyoMediaSettingsController.swift) | `round`, `preserveRoundZoom`, `roundBuiltInMicrophone`, `ultraWideRoundCamera`, `story`, `voiceBuiltInMicrophone`, `splitTranscription`, `offlineVoiceQueue`, `galleryCamera`, `galleryLiveCamera`, `galleryPhotoHD`, `attachmentPhotoHD`, `attachmentPhotoJPEG`, `outgoingPhotoSize`, `outgoingPhotoQuality`, `chatVideoProfile`, `roundBitrate`, `bottomVideoControls`, `combineGalleryMedia`, `quickTranslation`, `higherVideoQuality`, `confirmCall` | Signed-in simulator + device cases below | `KyoSettingsTests`, `KyoPhotoCompressionTests` |
| [DevEntry](../../KyoGram/KyoSettingsUI/KyoSettingsController.swift) | `standalone`, `shared` | iPhone + test account | `KyoSettingsTests` |
| [ProfilePreferenceEntry](../../KyoGram/KyoSettingsUI/KyoProfilePreferencesController.swift) | `option`, `alias`, `decoration` | Signed-in simulator; appropriate chat/content | `KyoProfileCardLayoutTests` |
| [LocalSendActivityEntry](../../KyoGram/KyoSettingsUI/KyoLocalSendActivityController.swift) | `consent`, `clear` | Signed-in simulator; appropriate chat/content | `KyoLocalSendDaysTests` |
| [TouchSoundEntry](../../KyoGram/KyoSettingsUI/KyoTouchSoundController.swift) | `choice`, `preview` | iPhone + test account | `KyoSettingsTests` |
| [AppearanceChoice](../../KyoGram/KyoSettingsUI/KyoAppearancePreferencesController.swift) | `profile`, `preset`, `accent`, `bubbles`, `senders`, `reset` | Signed-in simulator; appropriate chat/content | `KyoAppearanceProfilesTests` |
| [PreviewCleanupEntry](../../KyoGram/KyoSettingsUI/KyoPreviewCachePreferencesController.swift) | `interval`, `category` | Signed-in simulator; appropriate chat/content | `KyoSettingsTests` |
| [Privacy settings](../../KyoGram/KyoSettingsUI/KyoPrivacySettingsController.swift) | `GhostMode`, `HideTypingIndicator`, `HideRecordingIndicator`, `HideUploadIndicator`, `KeepPrivateChatsUnreadByDefault`, `ConfirmMarkReadThroughHere`, `SendWithoutSoundInGhostMode`, `AlwaysSendWithoutSound`, `HideMyNumberInSettings`, `HideAccountNameInNewNotifications`, `MarkPrivateChatsReadAfterReplying`, `WarnBeforeHttpLinksAndMini`, `editStopWords`, `SavePrivateChatStopWords`, `PrivacySettings_LastSeen` | Signed-in simulator + device cases below | `KyoPrivacySettingsTests`, `KyoNotificationPrivacyTests` |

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
