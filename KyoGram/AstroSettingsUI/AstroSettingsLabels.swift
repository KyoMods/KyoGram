import AstroSettings

extension AstroSettingsEntry {
    var group: AstroSettingsGroup {
        switch self {
        case .classicAppearance, .disableNativeGlass, .chatEffects, .appearancePresets, .localAppearanceThemes: return .appearance
        case .observedActivity, .observedActivityDescription, .readDates, .readDatesDescription, .activityPrivacy, .localHistory, .localHistoryDescription, .localHistoryLink, .chatOption(.fadeDeletedHistory, _), .localSendActivity, .botNotice: return .privacy
        case .chatOption, .messageMenuOption, .messageSwipeChoice, .quickRepliesLink, .touchSounds: return .chats
        case .profilePreferences: return .profiles
        case .foldersAtBottom, .hideTabBar: return .tabs
        case .localFolders: return .folders
        case .disableStorySwipe, .chatListPreferences: return .chatList
        case .stickerSize, .mediaSettings, .showStoryRepost, .localTranscription, .localTranscriptionDescription: return .media
        case .background, .backgroundDescription, .extended, .extendedDescription, .translation, .translationDescription, .localArchivePreview, .previewCache, .powerPreferences: return .tools
        }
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
    var routeKeywords: AstroSettingsLabel? {
        switch self {
        case .activityPrivacy:
            return .init("activity privacy hide typing recording upload", "приватность активности скрыть печатает запись отправка")
        case .localAppearanceThemes:
            return .init("themes accents palette bubble corners sender colors", "темы палитра акцент цвета имён углы пузырей")
        case .appearancePresets:
            return .init("import export transfer", "импорт экспорт перенос")
        case .profilePreferences:
            return .init("profile card v2 avatar layout floating bubbles", "карточка v2 аватар оформление профиля плавающие пузыри")
        case .mediaSettings:
            return .init("video message recording bitrate", "видео кружки запись битрейт")
        default:
            return nil
        }
    }

    var subtitle: AstroSettingsLabel? {
        switch self {
        case .classicAppearance: return .init("Reopen settings to apply its classic controls.", "Откройте настройки заново, чтобы применить оформление.")
        case .disableNativeGlass: return .init("Reopen screens or restart the app to refresh existing controls.", "Откройте экраны заново или перезапустите приложение, чтобы обновить оформление.")
        default: return nil
        }
    }

    var label: AstroSettingsLabel {
        switch self {
        case .mediaSettings: return .init("Camera & Calls", "Камера и звонки")
        case .activityPrivacy: return .init("Ghost Mode", "Режим призрака")
        case .touchSounds: return .init("Touch Sounds", "Звуки нажатий")
        case .chatEffects: return .init("Chat Effects", "Эффекты в чатах")
        case .localAppearanceThemes: return .init("KyoGram Appearance", "Темы оформления KyoGram")
        case .appearancePresets: return .init("Appearance Presets", "Наборы оформления")
        case .previewCache: return .init("Automatic Preview Cache Cleanup", "Автоочистка кеша предпросмотра")
        case .localFolders: return .init("Local and Smart Folders", "Локальные и умные папки")
        case .classicAppearance: return .init("Classic KyoGram Settings Appearance", "Классическое оформление настроек")
        case .disableNativeGlass: return .init("Use Classic Glass Instead of Liquid Glass", "Классическое стекло вместо Liquid Glass")
        case .showStoryRepost: return .init("Show Repost to Story in Share Sheet", "Репост в историю через меню «Поделиться»")
        case .botNotice: return .init("Warn on Opening Bot Chats", "Предупреждать при открытии чата с ботом")
        case .powerPreferences: return .init("Power and Animation", "Энергосбережение и анимация")
        case .profilePreferences: return .init("Profile Information", "Информация профиля")
        case .chatListPreferences: return .init("Chat List and Stories", "Список чатов и истории")
        case .messageSwipeChoice(.reply, _): return .init("Swipe a Message Bubble: Reply", "Свайп по сообщению: ответить")
        case .messageSwipeChoice(.off, _): return .init("Swipe a Message Bubble: Off", "Свайп по сообщению: выключить")
        case .messageSwipeChoice(.select, _): return .init("Swipe a Message Bubble: Select", "Свайп по сообщению: выбрать")
        case .messageSwipeChoice(.menu, _): return .init("Swipe a Message Bubble: Show Menu", "Свайп по сообщению: открыть меню")
        case .messageSwipeChoice(.reaction, _): return .init("Swipe a Message Bubble: Thumbs Up", "Свайп по сообщению: поставить 👍")
        case .messageMenuOption(.hideReply, _): return .init("Message Menu: Hide Reply", "Меню сообщения: скрыть ответ")
        case .messageMenuOption(.hidePins, _): return .init("Message Menu: Hide Pin and Unpin", "Меню сообщения: скрыть закрепление и открепление")
        case .messageMenuOption(.hideReport, _): return .init("Message Menu: Hide Report", "Меню сообщения: скрыть жалобу")
        case .messageMenuOption(.hideAuthorBlock, _): return .init("Message Menu: Hide Block Author", "Меню сообщения: скрыть блокировку автора")
        case .messageMenuOption(.hideSaveToFiles, _): return .init("Message Menu: Hide Save to Files", "Меню сообщения: скрыть сохранение в Файлы")
        case .messageMenuOption(.hideThread, _): return .init("Message Menu: Hide Thread", "Меню сообщения: скрыть переход в ветку")
        case .messageMenuOption(.showLimitedJSON, _): return .init("Message Menu: Offer Limited Text JSON", "Меню сообщения: показать сокращённый JSON текста")
        case .stickerSize(.compact, _): return .init("Compact Stickers", "Компактные стикеры")
        case .stickerSize(.regular, _): return .init("Standard Sticker Size", "Стандартный размер стикеров")
        case .stickerSize(.large, _): return .init("Large Stickers", "Крупные стикеры")
        case .localHistory: return .init("Keep Local Message History", "Хранить историю сообщений на устройстве")
        case .localHistoryDescription: return .init("Keep recent edits and deletions of ordinary text already visible on this device. No protected chats or media. Limited to 7 days and 128 entries; disabling clears this account's archive.", "Хранит правки и удаления обычного текста, уже виденного на устройстве. Защищённые чаты и медиа не сохраняются. Лимит: 7 дней и 128 записей. Выключение удалит архив этого аккаунта.")
        case .quickRepliesLink: return .init("Quick Replies", "Быстрые ответы")
        case .localHistoryLink: return .init("Local Message History", "Локальная история сообщений")
        case .chatOption(.fadeDeletedHistory, _): return .init("Dim Deleted Text in Local History", "Приглушать удалённый текст в локальной истории")
        case .chatOption(.repeatTextInComposer, _): return .init("Offer Repeat Text in the Message Menu", "Повтор текста через меню сообщения")
        case .chatOption(.confirmStickers, _): return .init("Confirm Before Sending Stickers", "Подтверждать отправку стикеров")
        case .chatOption(.confirmGIFs, _): return .init("Confirm Before Sending GIFs", "Подтверждать отправку GIF")
        case .chatOption(.hideGreetingSticker, _): return .init("Hide Greeting Stickers", "Скрыть приветственные стикеры")
        case .chatOption(.hideSponsoredMessages, _): return .init("Hide Sponsored Messages", "Скрыть спонсорские сообщения")
        case .chatOption(.doubleTapToEditOwnText, _): return .init("Double-Tap My Text Messages to Edit", "Двойное касание для правки своих сообщений")
        case .chatOption(.hideReactionChips, _): return .init("Hide Reaction Chips on Messages", "Скрыть реакции на сообщениях")
        case .chatOption(.hideRecordingButton, _): return .init("Hide the Recording Button", "Скрыть кнопку записи")
        case .chatOption(.hideSendAsButton, _): return .init("Hide Send As for My Account", "Скрыть выбор отправителя")
        case .chatOption(.wideChannelPosts, _): return .init("Expand Channel Posts to Available Width", "Развернуть публикации канала на всю ширину")
        case .chatOption(.hideSubscriberChannelButton, _): return .init("Hide Channel Subscriber Bar", "Скрыть панель подписчика канала")
        case .chatOption(.disableNextChannel, _): return .init("Don't Swipe to the Next Channel", "Не переходить свайпом к следующему каналу")
        case .chatOption(.disableNextTopic, _): return .init("Don't Swipe to the Next Topic", "Не переходить свайпом к следующей теме")
        case .chatOption(.timestampSeconds, _): return .init("Show Seconds in Message Times", "Показывать секунды во времени сообщения")
        case .chatOption(.hideStickerTimes, _): return .init("Hide the Time on Stickers", "Скрыть время на стикерах")
        case .chatOption(.defaultEmojiTab, _): return .init("Open the Emoji Tab by Default", "Открывать вкладку эмодзи по умолчанию")
        case .chatOption(.unicodeEmojiFirst, _): return .init("Put Standard Emoji First", "Сначала показывать стандартные эмодзи")
        case .chatOption(.exactViewCounts, _): return .init("Show Exact Post View Counts", "Показывать точное число просмотров")
        case .chatOption(.pollResultPreview, _): return .init("Offer Preview of Available Poll Results", "Предпросмотр доступных результатов опроса")
        case .localArchivePreview: return .init("Open Local Archive Preview", "Открыть локальный архив для просмотра")
        case .localSendActivity: return .init("My Local Activity", "Моя активность на устройстве")
        case .observedActivity: return .init("Save Observed Activity", "Сохранять замеченную активность")
        case .observedActivityDescription: return .init("Remember when a person was observed online on this account. A ~ marks an approximate time. Telegram may not provide an online status.", "Запоминает, когда аккаунт видел человека в сети. Знак ~ означает примерное время. Telegram может не предоставлять статус.")
        case .readDates: return .init("Save Read Dates", "Сохранять даты прочтения")
        case .readDatesDescription: return .init("Remember exact read dates for this account returned by Telegram when you view message details. Dates unavailable from Telegram cannot be recovered.", "Сохраняет точные даты прочтения, полученные от Telegram при просмотре сведений о сообщении. Недоступные даты восстановить нельзя.")
        case .background: return .init("Background Notifications", "Фоновые уведомления")
        case .backgroundDescription: return .init("Receive notifications in the background when standard push notifications are unavailable. Delivery depends on iOS limitations.", "Получать уведомления в фоне, если обычные push-уведомления недоступны. Доставка зависит от ограничений iOS.")
        case .extended: return .init("Extended Background Activity", "Продлённая фоновая активность")
        case .extendedDescription: return .init("Plays silent audio in the background and shows a Live Activity. May increase battery use and interfere with audio. Requires Background Notifications.", "Беззвучное аудио и Live Activity поддерживают работу в фоне. Может увеличивать расход заряда и мешать воспроизведению. Требуются фоновые уведомления.")
        case .localTranscription: return .init("Apple Voice Transcription", "Расшифровка голосовых через Apple")
        case .localTranscriptionDescription: return .init("Apple may receive selected voice messages to transcribe them.", "Для расшифровки выбранные голосовые сообщения могут передаваться Apple.")
        case .foldersAtBottom: return .init("Folders at Bottom", "Папки внизу")
        case .hideTabBar: return .init("Hide Bottom Navigation", "Скрыть нижнюю навигацию")
        case .disableStorySwipe: return .init("Disable Swipe to Open Story Camera", "Отключить открытие камеры историй свайпом")
        case .translation(.telegram, _): return .init("Translate with Telegram", "Перевод через Telegram")
        case .translation(.google, _): return .init("Translate with Google", "Перевод через Google")
        case .translation(.system, _): return .init("Translate with iOS", "Перевод средствами iOS")
        case .translationDescription: return .init("Telegram and Google receive the text you choose to translate. System translation depends on iOS and language availability.", "Telegram и Google получают текст, который вы выбрали для перевода. Системный перевод зависит от iOS и доступности языка.")
        }
    }
}
