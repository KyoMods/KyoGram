import KyoSettings

extension KyoChatEffect {
    var settingsLabel: KyoSettingsLabel {
        switch self {
        case .bubbleGlow: return .init("ChatEffects.MessageBubbleGlow", "Message Bubble Glow", "Свечение вокруг сообщений")
        case .hideDeleteParticles: return .init("ChatEffects.TurnOffDeletionParticles", "Turn Off Deletion Particles", "Отключить частицы при удалении")
        case .sendLandingPulse: return .init("ChatEffects.TextSendLandingPulse", "Text Send Landing Pulse", "Пружинящая анимация отправки")
        case .risingMessageText: return .init("ChatEffects.SlideInNewMessageText", "Slide In New Message Text", "Плавное появление текста")
        case .typingWave: return .init("ChatEffects.WaveTypingIndicator", "Wave Typing Indicator", "Волна в индикаторе набора")
        case .authorMiniAvatar: return .init("ChatEffects.MiniAvatarsByGroupSenderNames", "Mini Avatars by Group Sender Names", "Мини-аватары рядом с именами в группах")
        case .wallpaperGlow: return .init("ChatEffects.AnimateWallpaperGlow", "Animate Wallpaper Glow", "Анимированное свечение фона")
        case .winterWallpaper: return .init("ChatEffects.WinterSnowAndStringLights", "Winter Snow and String Lights", "Снег и гирлянда")
        case .messageGlassTint: return .init("ChatEffects.TintTranslucentTextBubbles", "Glass text bubbles", "Стеклянные текстовые сообщения")
        }
    }
}

extension KyoInlineButtonGlass {
    var settingsLabel: KyoSettingsLabel {
        switch self {
        case .stock: return .init("ChatEffects.DefaultButtons", "Default Buttons", "Обычные кнопки")
        case .system: return .init("ChatEffects.SystemGlassWhereAvailable", "System Glass Where Available", "Системный эффект стекла, если доступен")
        case .tinted: return .init("ChatEffects.AccentTintAndBlur", "Accent Tint and Blur", "Цветной фон с размытием")
        }
    }
}

let kyoInlineButtonsHeading = KyoSettingsLabel("ChatEffects.InlineMessageButtons", "INLINE MESSAGE BUTTONS", "Кнопки в сообщениях")

extension KyoProfileOption {
    var settingsLabel: KyoSettingsLabel {
        switch self {
        case .peerId: return .init("Profile.ShowPeerId", "Show Telegram ID", "Показывать ID Telegram")
        case .photoDataCenter: return .init("Profile.ShowPhotoDataCenter", "Show profile photo data center", "Показывать дата-центр фото профиля")
        case .creationDate: return .init("Profile.ShowGroupOrChannelCreationDate", "Show Group or Channel Creation Date", "Показывать дату создания группы или канала")
        case .registrationDate: return .init("Profile.ShowRegistrationMonthWhenTelegramProvides", "Show Registration Month When Telegram Provides It", "Показывать месяц регистрации, если он известен Telegram")
        case .mutualContact: return .init("Profile.ShowMutualContactStatus", "Show Mutual Contact Status", "Показывать, добавили ли вы друг друга в контакты")
        }
    }
}

extension KyoProfileDecoration {
    var settingsLabel: KyoSettingsLabel {
        switch self {
        case .statusGlass: return .init("Profile.GlassBehindProfileEmojiStatus", "Glass Behind Profile Emoji Status", "Стеклянный фон эмодзи-статуса")
        case .giftGlass: return .init("Profile.GlassBehindProfileGifts", "Glass Behind Profile Gifts", "Стеклянный фон подарков")
        case .avatarRing: return .init("Profile.AccentRingOnYourProfilePhoto", "Accent Ring on Your Profile Photo", "Обводка фото профиля")
        case .floatingBubbles: return .init("Profile.FloatingBubblesOnMyProfile", "Floating Bubbles on My Profile", "Пузырьки в моём профиле")
        case .cardLayout: return .init("Profile.AlternativeProfileCard", "Alternative Profile Card", "Альтернативная карточка профиля")
        }
    }
}

extension KyoChatListOption {
    var settingsLabel: KyoSettingsLabel {
        switch self {
        case .hideAllChatsTab: return .init("ChatList.HideAllChatsTabWhenFolders", "Hide All Chats Tab When Folders Exist", "Скрывать вкладку «Все чаты», если есть папки")
        case .compactFolderTitles: return .init("ChatList.ShorterFolderNames", "Shorter Folder Names", "Сокращать названия папок")
        case .rememberFolder: return .init("ChatList.RememberTheLastFolder", "Remember the Last Folder", "Запоминать последнюю открытую папку")
        case .compactRows: return .init("ChatList.CompactChats", "Compact Chats", "Компактный список чатов")
        case .compactPreview: return .init("ChatList.OneLineMessagePreviews", "One-Line Message Previews", "Текст сообщения в одну строку")
        case .disableSwipes: return .init("ChatList.DisableChatSwipeActions", "Disable Chat Swipe Actions", "Отключить действия с чатом по свайпу")
        case .hideDeleteSwipe: return .init("ChatList.RemoveDeleteFromSwipeActions", "Remove Delete from Swipe Actions", "Убрать удаление из действий по свайпу")
        case .hideStoryStrip: return .init("ChatList.HideStoriesAboveChats", "Hide Stories Above Chats", "Скрыть истории над списком чатов")
        case .confirmOpeningStory: return .init("ChatList.ConfirmOpeningStoriesFromChats", "Confirm Opening Stories from Chats", "Спрашивать перед открытием истории из чата")
        case .searchClockAndWeek: return .init("ChatList.ClockAndWeekUnderSearch", "Clock and Week Under Search", "Часы и неделя под строкой поиска")
        case .readingRows: return .init("ChatList.ReadingLayoutForChats", "Reading Layout for Chats", "Больше места для названий чатов")
        }
    }
}

let kyoProfileLocalAppearanceHeading = KyoSettingsLabel("Profile.LocalAppearance", "LOCAL APPEARANCE", "Оформление на этом устройстве")
let kyoProfileAliasPlaceholder = KyoSettingsLabel("Profile.YourLocalOnlyProfileName", "Your local-only profile name", "Ваше имя на этом устройстве")

extension KyoSettingsEntry {
    var detailSection: KyoSettingsDetailSection {
        switch self {
        case .localAppearanceThemes, .chatEffects, .appearancePresets, .appIcon:
            return .appearanceThemes
        case .classicAppearance, .disableNativeGlass:
            return .appearanceStyle
        case .activityPrivacy, .observedActivity, .observedActivityDescription, .readDates, .readDatesDescription:
            return .privacyGhost
        case .localHistory, .localHistoryDescription, .localHistoryLink, .chatOption(.fadeDeletedHistory, _), .localSendActivity:
            return .privacyHistory
        case .botNotice:
            return .privacySafety
        case .profilePreferences:
            return .profilesMain
        case .foldersAtBottom, .hideTabBar:
            return .tabsMain
        case .localFolders:
            return .foldersMain
        case .chatListPreferences, .disableStorySwipe:
            return .chatListMain
        case .autoReply, .quickRepliesLink, .touchSounds:
            return .chatsTools
        case .messageSwipeChoice:
            return .chatsSwipe
        case .chatOption:
            return .chatsBehavior
        case .messageMenuOption:
            return .chatsMenu
        case .appleMusicPlayerUI, .appleMusicLyricsEnabled, .appleMusicLyricsWordEmulation, .appleMusicAutoArtwork, .keepAudioInBackground, .fullScreenMusic:
            return .mediaMusic
        case .mediaSettings, .localTranscription, .localTranscriptionDescription, .showStoryRepost:
            return .mediaCameraAndVoice
        case .stickerSize:
            return .mediaStickers
        case .background, .backgroundDescription, .extended, .extendedDescription:
            return .toolsBackground
        case .translation, .translationDescription:
            return .toolsTranslation
        case .powerPreferences, .previewCache, .localArchivePreview:
            return .toolsSystem
        }
    }

    /// Explicit visual priority inside each detail section so flagship features
    /// appear first rather than sorted arbitrarily by internal stableId.
    var detailOrder: Int {
        switch self {
        case .localAppearanceThemes: return 0
        case .chatEffects: return 1
        case .appearancePresets: return 2
        case .appIcon: return 3
        case .classicAppearance: return 0
        case .disableNativeGlass: return 1

        case .activityPrivacy: return 0
        case .observedActivity: return 1
        case .observedActivityDescription: return 2
        case .readDates: return 3
        case .readDatesDescription: return 4
        case .localHistory: return 0
        case .localHistoryDescription: return 1
        case .localHistoryLink: return 2
        case .chatOption(.fadeDeletedHistory, _): return 3
        case .localSendActivity: return 4
        case .botNotice: return 0

        case .chatListPreferences: return 0
        case .disableStorySwipe: return 1

        case .autoReply: return 0
        case .quickRepliesLink: return 1
        case .touchSounds: return 2

        case .appleMusicPlayerUI: return 0
        case .appleMusicLyricsEnabled: return 1
        case .appleMusicLyricsWordEmulation: return 2
        case .appleMusicAutoArtwork: return 3
        case .keepAudioInBackground: return 4
        case .fullScreenMusic: return 5

        case .mediaSettings: return 0
        case .localTranscription: return 1
        case .localTranscriptionDescription: return 2
        case .showStoryRepost: return 3

        case .powerPreferences: return 0
        case .previewCache: return 1
        case .localArchivePreview: return 2

        default: return 10
        }
    }

    var group: KyoSettingsGroup {
        return self.detailSection.group
    }

    /// Footnotes accompany their controls in search; an explanation never appears on its own.
    var footnote: Self? {
        switch self {
        case .background: return .backgroundDescription
        case .extended: return .extendedDescription
        case .translation: return .translationDescription
        case .localTranscription: return .localTranscriptionDescription
        case .localHistory: return .localHistoryDescription
        case .observedActivity: return .observedActivityDescription
        case .readDates: return .readDatesDescription
        default: return nil
        }
    }

    var isFootnote: Bool {
        switch self {
        case .backgroundDescription, .extendedDescription, .translationDescription, .localTranscriptionDescription, .localHistoryDescription, .observedActivityDescription, .readDatesDescription: return true
        default: return false
        }
    }

    /// Words for controls actually present behind a disclosure. Matches open that
    /// existing submenu, never a speculative destination or a device-wide index.
    var routeKeywords: KyoSettingsLabel? {
        switch self {
        case .activityPrivacy:
            return .init("Settings.ActivityPrivacyHideTypingRecordingUpload", "activity privacy hide typing recording upload", "приватность активности скрыть печатает запись отправка")
        case .localAppearanceThemes:
            return .init("Settings.ThemesAccentsPaletteBubbleCornersSender", "themes accents palette bubble corners sender colors", "темы палитра акцент цвета имён углы пузырей")
        case .appearancePresets:
            return .init("Settings.ImportExportTransfer", "import export transfer", "импорт экспорт перенос")
        case .profilePreferences:
            return .init("Settings.ProfileCardV2AvatarLayoutFloating", "profile card v2 avatar layout floating bubbles dc", "карточка v2 аватар оформление профиля плавающие пузыри датацентр dc")
        case .mediaSettings:
            return .init("Settings.VideoMessageRecordingBitrate", "video message recording bitrate camera gallery photo calls voice", "видео кружки запись битрейт камера галерея фото звонки голос")
        case .autoReply:
            return .init("Settings.AutoReplyKeywords", "auto reply away message automatic responder", "автоответ автоответчик расписание личные чаты")
        case .touchSounds:
            return .init("Settings.TouchSoundsKeywords", "click tap chime audio feedback haptics", "клик щелчок звук нажатий отклик")
        case .appleMusicPlayerUI:
            return .init("Settings.AppleMusicPlayerKeywords", "music player now playing cover art backdrop", "музыка плеер обложка сейчас играет")
        case .appleMusicLyricsEnabled:
            return .init("Settings.AppleMusicLyricsKeywords", "lyrics karaoke text songs ttml lrc", "лирика тексты песен караоке слова")
        case .appleMusicLyricsWordEmulation:
            return .init("Settings.AppleMusicWordEmulationKeywords", "karaoke word syllable highlight sync lrc", "караоке пословно слоги подсветка синхронизация")
        case .appleMusicAutoArtwork:
            return .init("Settings.AppleMusicAutoArtworkKeywords", "album cover artwork lookup online", "обложка альбома автопоиск трек")
        default:
            return nil
        }
    }

    /// These are real controls behind the disclosure, using the same strings
    /// as the destination so localized queries reach the right settings page.
    var routeLabels: [KyoSettingsLabel] {
        switch self {
        case .chatEffects:
            return KyoChatEffect.allCases.map(\.settingsLabel) + [kyoInlineButtonsHeading] + KyoInlineButtonGlass.allCases.map(\.settingsLabel)
        case .profilePreferences:
            return KyoProfileOption.allCases.map(\.settingsLabel) + [kyoProfileAliasPlaceholder, kyoProfileLocalAppearanceHeading] + KyoProfileDecoration.allCases.map(\.settingsLabel)
        case .chatListPreferences:
            return KyoChatListOption.allCases.map(\.settingsLabel)
        case .localSendActivity:
            return [.init("LocalActivity.KeepLocalActivity", "Count days when I send messages", "Считать дни, когда я отправляю сообщения")]
        default:
            return []
        }
    }

    var subtitle: KyoSettingsLabel? {
        switch self {
        case .appleMusicPlayerUI:
            return .init("Media.AppleMusicPlayerUIDescription", "Full-screen Now Playing screen with animated cover backdrop, synced lyrics, sleek scrubber and queue.", "Полноэкранный плеер «Сейчас играет» с живым фоном по обложке, текстами песен, удобной перемоткой и очередью.")
        case .appleMusicLyricsEnabled:
            return .init("Media.AppleMusicLyricsEnabledDescription", "Shows synced karaoke and plain lyrics right inside the Apple Music style player.", "Показывает синхронизированные караоке-тексты и обычный текст прямо в плеере.")
        case .appleMusicLyricsWordEmulation:
            return .init("Media.AppleMusicLyricsWordEmulationDescription", "Tracks with real word or syllable timing always use their original sync. For line-synced tracks, smoothly highlights word by word; turn off for line-by-line highlight.", "Треки с реальной послоговой или пословной синхронизацией всегда используют исходные тайминги. Для построчных текстов плавно подсвечивает слова; выключите для построчной подсветки.")
        case .appleMusicAutoArtwork:
            return .init("Media.AppleMusicAutoArtworkDescription", "Automatically fetches high-resolution album artwork when an audio file has no embedded cover.", "Автоматически подгружает обложку в высоком качестве, если у аудиофайла нет встроенной обложки.")
        case .keepAudioInBackground:
            return .init("Media.KeepAudioInBackgroundDescription", "Keeps music and voice messages playing after leaving KyoGram, adds Lock Screen controls for voice messages, and ignores the proximity sensor while in the background.", "Музыка и голосовые сообщения продолжают играть после выхода из KyoGram; для голосовых появляются элементы на экране блокировки, а датчик приближения в фоне игнорируется.")
        case .fullScreenMusic:
            return .init("Media.FullScreenMusicPlayerDescription", "Expands the standard Telegram music playlist to full screen when Apple Music Style Player is off.", "Разворачивает стандартный плеер Telegram на весь экран, когда выключен плеер в стиле Apple Music.")
        case .mediaSettings:
            return .init("Settings.RowSubtitleCameraCalls", "Video messages, photo quality, voice & calls", "Кружки, качество фото и видео, голос, звонки")
        case .activityPrivacy:
            return .init("Settings.RowSubtitleGhostMode", "Hide typing, recording, read receipts", "Скрыть набор, запись и прочтение")
        case .autoReply:
            return .init("Settings.RowSubtitleAutoReply", "Auto-reply once a day in private chats", "Автоответ раз в день в личных чатах")
        case .quickRepliesLink:
            return .init("Settings.RowSubtitleQuickReplies", "Saved templates for fast chat replies", "Сохранённые шаблоны для быстрых ответов")
        case .touchSounds:
            return .init("Settings.RowSubtitleTouchSounds", "Subtle click feedback for taps & actions", "Мягкий отклик при нажатиях и действиях")
        case .appearancePresets:
            return .init("Settings.RowSubtitleAppearancePresets", "Import & export appearance files", "Импорт и экспорт файлов оформления")
        case .localSendActivity:
            return .init("Settings.RowSubtitleLocalSendStats", "Daily streak & local sending stats", "Локальная статистика дней отправки")
        case .localArchivePreview:
            return .init("Settings.RowSubtitleLocalArchive", "View saved ZIP or text chat archives", "Просмотр сохранённых ZIP и текстовых архивов")
        case .powerPreferences:
            return .init("Settings.RowSubtitlePower", "Frame rate limits & thermal protection", "Ограничение FPS и защита от нагрева")
        case .chatOption(.hideSponsoredMessages, _): return .init("Settings.SponsoredMessageCardsOnly", "Hides cards marked as sponsored by Telegram. Ads posted as ordinary messages are unchanged.", "Скрывает карточки, которые сам Telegram пометил как спонсорские. Реклама в обычных постах остаётся.")
        case .chatOption(.hideSubscriberChannelButton, _): return .init("Settings.SubscriberBarNotSubscriberCount", "Hides the bottom bar in channels you follow, not the subscriber count in the header.", "Скрывает нижнюю панель в каналах, на которые вы подписаны. Счётчик подписчиков в шапке не меняется.")
        case .chatOption(.hideSendAsButton, _): return .init("Settings.SendAsButtonForPersonalIdentity", "Hides the button when you are sending as yourself. It stays visible when another identity is selected.", "Скрывает кнопку «Отправить от имени», если вы пишете от себя. Если выбран другой отправитель, кнопка остаётся.")
        case .chatOption(.pollResultPreview, _): return .init("Settings.PollResultsAlreadyVisible", "Touch and hold a poll to preview results already visible to you. It does not show hidden results.", "Зажмите опрос, чтобы посмотреть уже доступные результаты. Скрытые результаты не отображаются.")
        case .classicAppearance: return .init("Settings.ReopenSettingsToApplyItsClassic", "Reopen settings to apply its classic controls.", "Откройте настройки заново, чтобы применить оформление.")
        case .disableNativeGlass: return .init("Settings.ReopenScreensOrRestartTheApp", "Reopen screens or restart the app to refresh existing controls.", "Откройте экраны заново или перезапустите приложение, чтобы обновить оформление.")
        default: return nil
        }
    }

    var label: KyoSettingsLabel {
        switch self {
        case .mediaSettings: return .init("Settings.CameraCalls", "Camera, Gallery & Calls", "Камера, галерея и звонки")
        case .appleMusicPlayerUI: return .init("Media.AppleMusicPlayerUI", "Apple Music Style Player", "Плеер в стиле Apple Music")
        case .appleMusicLyricsEnabled: return .init("Media.AppleMusicLyricsEnabled", "Lyrics in Player", "Тексты песен в плеере")
        case .appleMusicLyricsWordEmulation: return .init("Media.AppleMusicLyricsWordEmulation", "Word-by-Word Karaoke Emulation", "Эмуляция караоке по словам")
        case .appleMusicAutoArtwork: return .init("Media.AppleMusicAutoArtwork", "Online Cover Art Lookup", "Автопоиск обложек треков")
        case .keepAudioInBackground: return .init("Media.KeepAudioInBackground", "Keep Audio Playing in Background", "Воспроизводить аудио в фоне")
        case .fullScreenMusic: return .init("Media.FullScreenMusicPlayer", "Full-Screen Classic Player", "Полноэкранный классический плеер")
        case .activityPrivacy: return .init("Settings.GhostMode", "Ghost Mode", "Режим призрака")
        case .touchSounds: return .init("Settings.TouchSounds", "Touch Sounds", "Звуки нажатий")
        case .chatEffects: return .init("Settings.ChatEffects", "Chat Effects", "Эффекты в чатах")
        case .appIcon: return .init("Settings.AppIcon", "App Icon", "Иконка приложения")
        case .localAppearanceThemes: return .init("Settings.KyogramAppearance", "KyoGram Appearance", "Темы оформления KyoGram")
        case .appearancePresets: return .init("Settings.AppearancePresets", "Appearance Presets", "Наборы оформления")
        case .previewCache: return .init("Settings.AutomaticPreviewCacheCleanup", "Automatic Preview Cache Cleanup", "Автоочистка кеша предпросмотра")
        case .localFolders: return .init("Settings.LocalAndSmartFolders", "Local and Smart Folders", "Локальные и умные папки")
        case .classicAppearance: return .init("Settings.ClassicKyogramSettingsAppearance", "Classic KyoGram Settings Appearance", "Классическое оформление настроек")
        case .disableNativeGlass: return .init("Settings.UseClassicGlassInsteadOfLiquid", "Use Classic Glass Instead of Liquid Glass", "Классическое стекло вместо Liquid Glass")
        case .showStoryRepost: return .init("Settings.ShowRepostToStoryInShare", "Show Repost to Story in Share Sheet", "Репост в историю через меню «Поделиться»")
        case .botNotice: return .init("Settings.WarnOnOpeningBotChats", "Warn on Opening Bot Chats", "Предупреждать при открытии чата с ботом")
        case .powerPreferences: return .init("Settings.PowerAndAnimation", "Power and Animation", "Энергосбережение и анимация")
        case .profilePreferences: return .init("Settings.ProfileInformation", "Profile Information", "Информация профиля")
        case .chatListPreferences: return .init("Settings.ChatListAndStories", "Chat List and Stories", "Список чатов и истории")
        case .messageSwipeChoice(.reply, _): return .init("Settings.SwipeAMessageBubbleReply", "Swipe a Message Bubble: Reply", "Свайп по сообщению: ответить")
        case .messageSwipeChoice(.off, _): return .init("Settings.SwipeAMessageBubbleOff", "Swipe a Message Bubble: Off", "Свайп по сообщению: выключить")
        case .messageSwipeChoice(.select, _): return .init("Settings.SwipeAMessageBubbleSelect", "Swipe a Message Bubble: Select", "Свайп по сообщению: выбрать")
        case .messageSwipeChoice(.menu, _): return .init("Settings.SwipeAMessageBubbleShowMenu", "Swipe a Message Bubble: Show Menu", "Свайп по сообщению: открыть меню")
        case .messageSwipeChoice(.reaction, _): return .init("Settings.SwipeAMessageBubbleThumbsUp", "Swipe a Message Bubble: Thumbs Up", "Свайп по сообщению: поставить 👍")
        case .messageMenuOption(.hideReply, _): return .init("Settings.MessageMenuHideReply", "Message Menu: Hide Reply", "Меню сообщения: скрыть ответ")
        case .messageMenuOption(.hidePins, _): return .init("Settings.MessageMenuHidePinAndUnpin", "Message Menu: Hide Pin and Unpin", "Меню сообщения: скрыть закрепление и открепление")
        case .messageMenuOption(.hideReport, _): return .init("Settings.MessageMenuHideReport", "Message Menu: Hide Report", "Меню сообщения: скрыть жалобу")
        case .messageMenuOption(.hideAuthorBlock, _): return .init("Settings.MessageMenuHideBlockAuthor", "Message Menu: Hide Block Author", "Меню сообщения: скрыть блокировку автора")
        case .messageMenuOption(.hideSaveToFiles, _): return .init("Settings.MessageMenuHideSaveToFiles", "Message Menu: Hide Save to Files", "Меню сообщения: скрыть сохранение в Файлы")
        case .messageMenuOption(.hideThread, _): return .init("Settings.MessageMenuHideThread", "Message Menu: Hide Thread", "Меню сообщения: скрыть переход в ветку")
        case .messageMenuOption(.showLimitedJSON, _): return .init("Settings.MessageMenuOfferLimitedTextJson", "Message Menu: Preview My Text as JSON", "Меню сообщения: посмотреть свой текст в JSON")
        case .stickerSize(.compact, _): return .init("Settings.CompactStickers", "Compact Stickers", "Компактные стикеры")
        case .stickerSize(.regular, _): return .init("Settings.StandardStickerSize", "Standard Sticker Size", "Стандартный размер стикеров")
        case .stickerSize(.large, _): return .init("Settings.LargeStickers", "Large Stickers", "Крупные стикеры")
        case .localHistory: return .init("Settings.KeepLocalMessageHistory", "Keep Local Message History", "Хранить историю сообщений на устройстве")
        case .localHistoryDescription: return .init("Settings.KeepRecentEditsAndDeletionsOf", "Keep recent edits and deletions of ordinary text already visible on this device. No protected chats or media. Limited to 7 days and 128 entries; disabling clears this account's archive.", "Хранит правки и удаления обычного текста, уже виденного на устройстве. Защищённые чаты и медиа не сохраняются. Лимит: 7 дней и 128 записей. Выключение удалит архив этого аккаунта.")
        case .quickRepliesLink: return .init("Settings.QuickReplies", "Quick Replies", "Быстрые ответы")
        case .autoReply: return .init("Settings.AutoReply", "Auto-Responder", "Автоответчик")
        case .localHistoryLink: return .init("Settings.LocalMessageHistory", "Local Message History", "Локальная история сообщений")
        case .chatOption(.fadeDeletedHistory, _): return .init("Settings.DimDeletedTextInLocalHistory", "Dim Deleted Text in Local History", "Приглушать удалённый текст в локальной истории")
        case .chatOption(.repeatTextInComposer, _): return .init("Settings.OfferRepeatTextInTheMessage", "Offer Repeat Text in the Message Menu", "Повтор текста через меню сообщения")
        case .chatOption(.confirmStickers, _): return .init("Settings.ConfirmBeforeSendingStickers", "Confirm Before Sending Stickers", "Подтверждать отправку стикеров")
        case .chatOption(.confirmGIFs, _): return .init("Settings.ConfirmBeforeSendingGifs", "Confirm Before Sending GIFs", "Подтверждать отправку GIF")
        case .chatOption(.hideGreetingSticker, _): return .init("Settings.HideGreetingStickers", "Hide Greeting Stickers", "Скрыть приветственные стикеры")
        case .chatOption(.hideSponsoredMessages, _): return .init("Settings.HideSponsoredMessages", "Hide Sponsored Messages", "Скрыть спонсорские сообщения")
        case .chatOption(.doubleTapToEditOwnText, _): return .init("Settings.DoubleTapMyTextMessagesTo", "Double-Tap My Text Messages to Edit", "Двойное касание для правки своих сообщений")
        case .chatOption(.hideReactionChips, _): return .init("Settings.HideReactionChipsOnMessages", "Hide Reaction Chips on Messages", "Скрыть реакции на сообщениях")
        case .chatOption(.hideRecordingButton, _): return .init("Settings.HideTheRecordingButton", "Hide the Recording Button", "Скрыть кнопку записи")
        case .chatOption(.hideSendAsButton, _): return .init("Settings.HideSendAsForMyAccount", "Hide Send As for My Account", "Скрыть выбор отправителя")
        case .chatOption(.wideChannelPosts, _): return .init("Settings.ExpandChannelPostsToAvailableWidth", "Expand Channel Posts to Available Width", "Развернуть публикации канала на всю ширину")
        case .chatOption(.hideSubscriberChannelButton, _): return .init("Settings.HideChannelSubscriberBar", "Hide Channel Subscriber Bar", "Скрыть панель подписчиков канала")
        case .chatOption(.disableNextChannel, _): return .init("Settings.DonTSwipeToTheNext", "Don't Swipe to the Next Channel", "Не переходить свайпом к следующему каналу")
        case .chatOption(.disableNextTopic, _): return .init("Settings.DonTSwipeToTheNext2", "Don't Swipe to the Next Topic", "Не переходить свайпом к следующей теме")
        case .chatOption(.timestampSeconds, _): return .init("Settings.ShowSecondsInMessageTimes", "Show Seconds in Message Times", "Показывать секунды во времени сообщения")
        case .chatOption(.hideStickerTimes, _): return .init("Settings.HideTheTimeOnStickers", "Hide the Time on Stickers", "Скрыть время на стикерах")
        case .chatOption(.defaultEmojiTab, _): return .init("Settings.OpenTheEmojiTabByDefault", "Open the Emoji Tab by Default", "Открывать вкладку эмодзи по умолчанию")
        case .chatOption(.unicodeEmojiFirst, _): return .init("Settings.PutStandardEmojiFirst", "Put Standard Emoji First", "Сначала показывать стандартные эмодзи")
        case .chatOption(.exactViewCounts, _): return .init("Settings.ShowExactPostViewCounts", "Show Exact Post View Counts", "Показывать точное число просмотров")
        case .chatOption(.pollResultPreview, _): return .init("Settings.OfferPreviewOfAvailablePollResults", "Show Results Preview in Poll Menu", "Показывать результаты в меню опроса")
        case .localArchivePreview: return .init("Settings.OpenLocalArchivePreview", "Open Local Archive Preview", "Открыть локальный архив для просмотра")
        case .localSendActivity: return .init("Settings.MyLocalActivity", "My Message-Sending Statistics", "Моя статистика отправок")
        case .observedActivity: return .init("Settings.SaveObservedActivity", "Save Observed Activity", "Сохранять замеченную активность")
        case .observedActivityDescription: return .init("Settings.RememberWhenAPersonWasObserved", "Remember when a person was observed online on this account. A ~ marks an approximate time. Telegram may not provide an online status.", "Запоминает, когда аккаунт видел человека в сети. Знак ~ означает примерное время. Telegram может не предоставлять статус.")
        case .readDates: return .init("Settings.SaveReadDates", "Save Read Dates", "Сохранять даты прочтения")
        case .readDatesDescription: return .init("Settings.RememberExactReadDatesForThis", "Remember exact read dates for this account returned by Telegram when you view message details. Dates unavailable from Telegram cannot be recovered.", "Сохраняет точные даты прочтения, полученные от Telegram при просмотре сведений о сообщении. Недоступные даты восстановить нельзя.")
        case .background: return .init("Settings.BackgroundNotifications", "Background Notifications", "Фоновые уведомления")
        case .backgroundDescription: return .init("Settings.ReceiveNotificationsInTheBackgroundWhen", "Receive notifications in the background when standard push notifications are unavailable. Delivery depends on iOS limitations.", "Получать уведомления в фоне, если обычные push-уведомления недоступны. Доставка зависит от ограничений iOS.")
        case .extended: return .init("Settings.ExtendedBackgroundActivity", "Extended Background Activity", "Продлённая фоновая активность")
        case .extendedDescription: return .init("Settings.PlaysSilentAudioInTheBackground", "Plays silent audio in the background and shows a Live Activity. May increase battery use and interfere with audio. Requires Background Notifications.", "Беззвучное аудио и Live Activity поддерживают работу в фоне. Может увеличивать расход заряда и мешать воспроизведению. Требуются фоновые уведомления.")
        case .localTranscription: return .init("Settings.AppleVoiceTranscription", "Apple Voice Transcription", "Расшифровка голосовых через Apple")
        case .localTranscriptionDescription: return .init("Settings.AppleVoiceOnDeviceDescription", "Transcribes downloaded voice messages on this device using the app language. Audio is not sent to Apple.", "Расшифровывает скачанные голосовые сообщения на устройстве, на языке приложения. Аудио не отправляется Apple.")
        case .foldersAtBottom: return .init("Settings.FoldersAtBottom", "Folders at Bottom", "Папки внизу")
        case .hideTabBar: return .init("Settings.HideBottomNavigation", "Hide Bottom Navigation", "Скрыть нижнюю навигацию")
        case .disableStorySwipe: return .init("Settings.DisableSwipeToOpenStoryCamera", "Disable Swipe to Open Story Camera", "Отключить открытие камеры историй свайпом")
        case .translation(.telegram, _): return .init("Settings.TranslateWithTelegram", "Translate with Telegram", "Перевод через Telegram")
        case .translation(.google, _): return .init("Settings.TranslateWithGoogle", "Translate with Google", "Перевод через Google")
        case .translation(.system, _): return .init("Settings.TranslateWithIos", "Translate with iOS", "Перевод средствами iOS")
        case .translationDescription: return .init("Settings.TelegramAndGoogleReceiveTheText", "Telegram and Google receive the text you choose to translate. System translation depends on iOS and language availability.", "Telegram и Google получают текст, который вы выбрали для перевода. Системный перевод зависит от iOS и доступности языка.")
        }
    }
}
