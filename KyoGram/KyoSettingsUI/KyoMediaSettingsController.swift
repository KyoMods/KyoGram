import AVFoundation
import LegacyComponents // KYOGRAM: query the device used by the stock chat camera.
import AccountContext
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

private enum KyoChatVideoSide: CaseIterable {
    case front
    case rear

    var cameraPosition: PGCameraPosition {
        switch self {
        case .front: return PGCameraPositionFront
        case .rear: return PGCameraPositionRear
        }
    }

    func title(_ language: KyoSettingsLanguage) -> String {
        switch self {
        case .front: return language.text("Media.ChatVideoCameraFront", "Chat Video Camera: Front", "Фронтальная камера для видео в чате")
        case .rear: return language.text("Media.ChatVideoCameraRear", "Chat Video Camera: Rear", "Основная камера для видео в чате")
        }
    }
}

private enum KyoMediaSettingsEntry: ItemListNodeEntry {
    case roundHeader
    case round(KyoRoundCamera, Bool)
    case preserveRoundZoom(Bool)
    case roundBuiltInMicrophone(Bool)
    case ultraWideRoundCamera(Bool)
    case storyHeader
    case story(KyoStoryCamera, Bool)
    case voiceHeader
    case voiceBuiltInMicrophone(Bool)
    case splitTranscription(Bool)
    case offlineVoiceQueue(Bool)
    case offlineVoiceQueueDescription
    case galleryHeader
    case galleryCamera(Bool)
    case galleryLiveCamera(Bool, Bool)
    case galleryPhotoHD(Bool)
    case attachmentPhotoHeader
    case attachmentPhotoHD(Bool)
    case attachmentPhotoJPEG(KyoCapturedPhotoJPEG, Bool)
    case attachmentPhotoDescription
    case outgoingPhotoSizeHeader
    case outgoingPhotoSize(KyoOutgoingPhotoSize, Bool)
    case outgoingPhotoQualityHeader
    case outgoingPhotoQuality(KyoOutgoingPhotoQuality, Bool)
    case outgoingPhotoDescription
    case chatVideoProfileHeader(KyoChatVideoSide)
    case chatVideoProfile(KyoChatVideoSide, KyoChatVideoProfile, Bool)
    case chatVideoProfileDescription
    case roundVideoQualityHeader
    case roundBitrate(KyoRoundBitrate, Bool)
    case roundBitrateDescription
    case bottomVideoControls(Bool)
    case combineGalleryMedia(Bool)
    case musicHeader
    case fullScreenMusic(Bool)
    case appleMusicPlayerUI(Bool)
    case appleMusicPlayerUIDescription
    case keepAudioInBackground(Bool)
    case keepAudioInBackgroundDescription
    case translationHeader
    case quickTranslation(Bool)
    case quickTranslationDescription
    case videoHeader
    case higherVideoQuality(Bool)
    case callHeader
    case confirmCall(Bool)

    var section: ItemListSectionId {
        switch self {
        case .roundHeader, .round, .preserveRoundZoom, .roundBuiltInMicrophone, .ultraWideRoundCamera: return 0
        case .storyHeader, .story: return 1
        case .voiceHeader, .voiceBuiltInMicrophone, .splitTranscription, .offlineVoiceQueue, .offlineVoiceQueueDescription: return 2
        case .callHeader, .confirmCall: return 3
        case .galleryHeader, .galleryCamera, .galleryLiveCamera, .galleryPhotoHD, .bottomVideoControls, .combineGalleryMedia: return 4
        case .attachmentPhotoHeader, .attachmentPhotoHD, .attachmentPhotoJPEG, .attachmentPhotoDescription: return 5
        case .videoHeader, .higherVideoQuality: return 6
        case .roundVideoQualityHeader, .roundBitrate, .roundBitrateDescription: return 7
        case .translationHeader, .quickTranslation, .quickTranslationDescription: return 8
        case .musicHeader, .fullScreenMusic, .appleMusicPlayerUI, .appleMusicPlayerUIDescription, .keepAudioInBackground, .keepAudioInBackgroundDescription: return 9
        case .outgoingPhotoSizeHeader, .outgoingPhotoSize: return 10
        case .outgoingPhotoQualityHeader, .outgoingPhotoQuality, .outgoingPhotoDescription: return 11
        case let .chatVideoProfileHeader(side), let .chatVideoProfile(side, _, _): return side == .front ? 12 : 13
        case .chatVideoProfileDescription: return 13
        }
    }

    var stableId: Int {
        switch self {
        case .roundHeader: return 0
        case let .round(value, _): return 1 + (KyoRoundCamera.allCases.firstIndex(of: value) ?? 0)
        case .preserveRoundZoom: return 8
        case .roundBuiltInMicrophone: return 9
        case .ultraWideRoundCamera: return 7
        case .storyHeader: return 10
        case let .story(value, _): return 11 + (KyoStoryCamera.allCases.firstIndex(of: value) ?? 0)
        case .voiceHeader: return 20
        case .voiceBuiltInMicrophone: return 21
        case .splitTranscription: return 22
        case .offlineVoiceQueue: return 23
        case .offlineVoiceQueueDescription: return 24
        case .callHeader: return 30
        case .confirmCall: return 31
        case .galleryHeader: return 40
        case .galleryCamera: return 41
        case .galleryLiveCamera: return 42
        case .galleryPhotoHD: return 43
        case .bottomVideoControls: return 44
        case .combineGalleryMedia: return 45
        case .attachmentPhotoHeader: return 50
        case .attachmentPhotoHD: return 51
        case let .attachmentPhotoJPEG(value, _): return 52 + (KyoCapturedPhotoJPEG.allCases.firstIndex(of: value) ?? 0)
        case .attachmentPhotoDescription: return 56
        case .videoHeader: return 60
        case .higherVideoQuality: return 61
        case .roundVideoQualityHeader: return 70
        case let .roundBitrate(value, _): return 71 + (KyoRoundBitrate.allCases.firstIndex(of: value) ?? 0)
        case .roundBitrateDescription: return 75
        case .translationHeader: return 80
        case .quickTranslation: return 81
        case .quickTranslationDescription: return 82
        case .musicHeader: return 90
        case .fullScreenMusic: return 91
        case .appleMusicPlayerUI: return 92
        case .appleMusicPlayerUIDescription: return 93
        case .keepAudioInBackground: return 94
        case .keepAudioInBackgroundDescription: return 95
        case .outgoingPhotoSizeHeader: return 100
        case let .outgoingPhotoSize(value, _): return 101 + (KyoOutgoingPhotoSize.allCases.firstIndex(of: value) ?? 0)
        case .outgoingPhotoQualityHeader: return 110
        case let .outgoingPhotoQuality(value, _): return 111 + (KyoOutgoingPhotoQuality.allCases.firstIndex(of: value) ?? 0)
        case .outgoingPhotoDescription: return 115
        case let .chatVideoProfileHeader(side): return side == .front ? 120 : 130
        case let .chatVideoProfile(side, profile, _):
            return (side == .front ? 121 : 131) + (KyoChatVideoProfile.allCases.firstIndex(of: profile) ?? 0)
        case .chatVideoProfileDescription: return 136
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let update = arguments as! (KyoMediaSettingsEntry) -> Void
        switch self {
        case .roundHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.VideoMessageCamera", "Video Message Camera", "Камера для видеосообщений"), sectionId: self.section)
        case .storyHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.StoryCamera", "Story Camera", "Камера для историй"), sectionId: self.section)
        case .voiceHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.VoiceMessages", "Voice Messages", "Голосовые сообщения"), sectionId: self.section)
        case .galleryHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.AttachmentGallery", "Attachment Gallery", "Галерея вложений"), sectionId: self.section)
        case .callHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.Calls", "Calls", "Звонки"), sectionId: self.section)
        case let .round(value, selected):
            let title: String
            switch value {
            case .front: title = language.text("Media.FrontCamera", "Front Camera", "Фронтальная камера")
            case .back: title = language.text("Media.RearCamera", "Rear Camera", "Основная камера")
            case .lastUsed: title = language.text("Media.LastUsedCamera", "Last Used Camera", "Последняя использованная камера")
            case .ask: title = language.text("Media.AskEachTime", "Ask Each Time", "Спрашивать каждый раз")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.round(value, true)) })
        case let .story(value, selected):
            let title: String
            switch value {
            case .lastUsed: title = language.text("Media.LastUsedCamera", "Last Used Camera", "Последняя использованная камера")
            case .front: title = language.text("Media.FrontCamera", "Front Camera", "Фронтальная камера")
            case .back: title = language.text("Media.RearCamera", "Rear Camera", "Основная камера")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.story(value, true)) })
        case let .preserveRoundZoom(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.KeepZoomWhenSwitchingCameras", "Keep Zoom When Switching Cameras", "Сохранять масштаб при смене камеры"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.preserveRoundZoom($0)) })
        case let .ultraWideRoundCamera(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.Use05RearCameraWhen", "Use 0.5× Rear Camera When Available", "Использовать камеру 0,5×, если она доступна"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.ultraWideRoundCamera($0)) })
        case let .roundBuiltInMicrophone(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.PreferBuiltInMicrophone", "Prefer Built-in Microphone", "Предпочитать встроенный микрофон"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.roundBuiltInMicrophone($0)) })
        case let .voiceBuiltInMicrophone(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.PreferBuiltInMicrophone", "Prefer Built-in Microphone", "Предпочитать встроенный микрофон"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.voiceBuiltInMicrophone($0)) })
        case let .offlineVoiceQueue(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.QueueDownloadedVoiceAndVideoMessages", "Queue Downloaded Voice and Video Messages", "Воспроизводить загруженные голосовые и видеосообщения подряд"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.offlineVoiceQueue($0)) })
        case .offlineVoiceQueueDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.ContinueWithDownloadedMessagesInThis", "Continue with downloaded messages in this chat. No next clip is downloaded. Tapping an undownloaded clip still opens it normally without starting a queue.", "Подряд воспроизводятся только уже загруженные сообщения этого чата. Нажатие на незагруженное сообщение открывает его как обычно, без очереди.")), sectionId: self.section)
        case let .splitTranscription(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.SplitTranscriptsBySentence", "Split Transcripts by Sentence", "Делить расшифровку на предложения"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.splitTranscription($0)) })
        case let .galleryCamera(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.ShowGalleryCamera", "Show Gallery Camera", "Показывать камеру в галерее"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.galleryCamera($0)) })
        case let .galleryLiveCamera(value, isEnabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.LiveCameraPreview", "Live Camera Preview", "Показывать изображение с камеры"), value: value, enabled: isEnabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.galleryLiveCamera($0, isEnabled)) })
        case let .galleryPhotoHD(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.DefaultToHdForPhotos", "Default to HD for Photos", "Выбирать HD для фото по умолчанию"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.galleryPhotoHD($0)) })
        case .attachmentPhotoHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.ChatCameraPhotos", "Chat Camera Photos", "Фото с камеры чата"), sectionId: self.section)
        case let .attachmentPhotoHD(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.DefaultToHdForCapturedPhotos", "Default to HD for Captured Photos", "Снимать фото в HD по умолчанию"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.attachmentPhotoHD($0)) })
        case let .attachmentPhotoJPEG(value, selected):
            let title: String
            switch value {
            case .compact: title = language.text("Media.CompactJpeg", "Compact JPEG", "JPEG малого размера")
            case .standard: title = language.text("Media.StandardJpeg", "Standard JPEG", "Стандартный JPEG")
            case .maximum: title = language.text("Media.MaximumQualityJpeg", "Maximum-quality JPEG", "JPEG максимального качества")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.attachmentPhotoJPEG(value, true)) })
        case .attachmentPhotoDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.JpegQualityControlsTheOriginalCaptured", "JPEG quality controls the original captured photo. Telegram can still resize or recompress it when sending.", "Качество JPEG применяется к исходному снимку. При отправке Telegram может уменьшить или повторно сжать фото.")), sectionId: self.section)
        case .roundVideoQualityHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.VideoMessageRecordingQuality", "Video Message Recording Quality", "Качество записи видеосообщений"), sectionId: self.section)
        case let .roundBitrate(value, selected):
            let title: String
            switch value {
            case .compact: title = language.text("Media.Compact075Mbps", "Compact (0.75 Mbps)", "Компактное (0,75 Мбит/с)")
            case .standard: title = language.text("Media.AutomaticBitrate", "Automatic Bitrate", "Автоматический битрейт")
            case .high: title = language.text("Media.High18Mbps", "High (1.8 Mbps)", "Высокое (1,8 Мбит/с)")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.roundBitrate(value, true)) })
        case .roundBitrateDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.ChangesTheRecordedVideoTrimmingA", "Changes the recorded video. Trimming a clip may re-encode it at a different bitrate.", "Настройка влияет на запись. При обрезке видео может быть перекодировано с другим битрейтом.")), sectionId: self.section)
        case let .combineGalleryMedia(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.BrowsePhotosVideosAndGifsTogether", "Browse Photos, Videos and GIFs Together", "Показывать фото, видео и GIF вместе"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.combineGalleryMedia($0)) })
        case let .bottomVideoControls(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.VideoControlsNearBottom", "Video Controls Near Bottom", "Размещать кнопки плеера внизу"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.bottomVideoControls($0)) })
        case .translationHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.ChatTranslation", "Chat Translation", "Перевод в чате"), sectionId: self.section)
        case let .quickTranslation(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.QuickTranslateButton", "Quick Translate Button", "Кнопка быстрого перевода"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.quickTranslation($0)) })
        case let .chatVideoProfileHeader(side):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: side.title(language), sectionId: self.section)
        case let .chatVideoProfile(side, profile, selected):
            let title = profile.format.map { language.text("Media.Value0P1Fps", "{0}p · {1} FPS", "{0}p · {1} кадр/с", arguments: [String($0.height), String($0.fps)]) } ?? language.text("Media.Automatic", "Automatic", "Автоматически")
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.chatVideoProfile(side, profile, true)) })
        case .chatVideoProfileDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.AppliesToNewVideosRecordedIn", "Applies to new videos recorded in the chat camera. Unsupported formats fall back to Automatic. Telegram may resize a video when sending it.", "Применяется к новым видео, снятым в чате. Если формат не поддерживается, камера выберет его автоматически. При отправке Telegram может изменить разрешение.")), sectionId: self.section)
        case .outgoingPhotoSizeHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.SentPhotosMaximumSize", "Sent Photos: Maximum Size", "Максимальный размер отправляемых фото"), sectionId: self.section)
        case let .outgoingPhotoSize(value, selected):
            let title = value.maximumSide.map { language.text("Media.Value0PxOnTheLongestSide", "{0} px on the longest side", "{0} пикс. по длинной стороне", arguments: [String($0)]) } ?? language.text("Media.TelegramDefault", "Telegram Default", "Как в Telegram")
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.outgoingPhotoSize(value, true)) })
        case .outgoingPhotoQualityHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.SentPhotosJpegQuality", "Sent Photos: JPEG Quality", "Качество JPEG при отправке фото"), sectionId: self.section)
        case let .outgoingPhotoQuality(value, selected):
            let title = value.jpegPercentage.map { "\($0)%" } ?? language.text("Media.TelegramDefault", "Telegram Default", "Как в Telegram")
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.outgoingPhotoQuality(value, true)) })
        case .outgoingPhotoDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.ChangesOrdinaryPhotosSelectedFromPhotos", "Changes ordinary photos selected from Photos or taken in chat before uploading. HD, files and protected photos keep their usual behavior.", "Настройка применяется перед отправкой к обычным фото из галереи или камеры чата. Она не влияет на HD-фото, файлы и защищённые фото.")), sectionId: self.section)
        case .musicHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.Music", "Music", "Музыка"), sectionId: self.section)
        case let .fullScreenMusic(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.FullScreenMusicPlayer", "Full-Screen Music Player", "Полноэкранный плеер"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.fullScreenMusic($0)) })
        case let .appleMusicPlayerUI(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.AppleMusicPlayerUI", "Apple Music UI", "Плеер в стиле Apple Music"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.appleMusicPlayerUI($0)) })
        case .appleMusicPlayerUIDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.AppleMusicPlayerUIDescription", "Replaces the music player with a full-screen Now Playing layout with blurred artwork, capsule scrubber, volume bar and queue toggle.", "Заменяет музыкальный плеер полноэкранным экраном «Сейчас играет» с размытой обложкой, капсульной шкалой, громкостью и переключением очереди.")), sectionId: self.section)
        case let .keepAudioInBackground(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.KeepAudioInBackground", "Keep Audio Playing in Background", "Воспроизводить аудио в фоне"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.keepAudioInBackground($0)) })
        case .keepAudioInBackgroundDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.KeepAudioInBackgroundDescription", "Keeps music and voice messages playing after leaving KyoGram, adds Lock Screen controls for voice messages, and ignores the proximity sensor while in the background.", "Музыка и голосовые сообщения продолжают играть после выхода из KyoGram; для голосовых появляются элементы на экране блокировки, а датчик приближения в фоне игнорируется.")), sectionId: self.section)
        case .quickTranslationDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("Media.OpensTelegramOrIosTranslationFor", "Opens Telegram or iOS translation for eligible incoming text when you tap Translate. No text is sent automatically.", "Нажмите «Перевести», чтобы перевести входящий текст средствами Telegram или iOS, если перевод доступен. Текст не отправляется автоматически.")), sectionId: self.section)
        case .videoHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("Media.OrdinaryVideos", "Ordinary Videos", "Обычные видео"), sectionId: self.section)
        case let .higherVideoQuality(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.HigherQualityByDefault", "Higher Quality by Default", "Высокое качество по умолчанию"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.higherVideoQuality($0)) })
        case let .confirmCall(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: language.text("Media.ConfirmBeforeCalling", "Confirm Before Calling", "Подтверждать звонки"), value: value, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { update(.confirmCall($0)) })
        }
    }
}

func kyoMediaSettingsController(context: AccountContext) -> ViewController {
    let settings = KyoMediaSettings()
    let changes = ValuePromise<Int>(0)
    var version = 0
    let update: (KyoMediaSettingsEntry) -> Void = { entry in
        switch entry {
        case let .round(value, _): settings.roundCamera = value
        case let .story(value, _): settings.storyCamera = value
        case let .preserveRoundZoom(value): settings.preserveRoundZoom = value
        case let .roundBuiltInMicrophone(value): settings.roundBuiltInMicrophone = value
        case let .ultraWideRoundCamera(value): settings.ultraWideRoundCamera = value
        case let .voiceBuiltInMicrophone(value): settings.voiceBuiltInMicrophone = value
        case let .splitTranscription(value): settings.splitTranscription = value
        case let .offlineVoiceQueue(value): settings.offlineVoiceQueue = value
        case let .confirmCall(value): settings.confirmOutgoingCall = value
        case let .galleryCamera(value): settings.galleryCamera = value
        case let .galleryLiveCamera(value, _): settings.galleryLiveCameraPreview = value
        case let .galleryPhotoHD(value): settings.galleryPhotoHD = value
        case let .attachmentPhotoHD(value): settings.capturedPhotoHD = value
        case let .attachmentPhotoJPEG(value, _): settings.capturedPhotoJPEG = value
        case let .higherVideoQuality(value): settings.higherVideoQuality = value
        case let .bottomVideoControls(value): settings.bottomVideoControls = value
        case let .combineGalleryMedia(value): settings.combineGalleryMedia = value
        case let .roundBitrate(value, _): settings.roundBitrate = value
        case let .quickTranslation(value): settings.showQuickTranslation = value
        case let .fullScreenMusic(value): settings.fullScreenMusicPlayer = value
        case let .appleMusicPlayerUI(value): settings.appleMusicPlayerUI = value
        case let .keepAudioInBackground(value): settings.keepAudioPlayingInBackground = value
        case let .outgoingPhotoSize(value, _): settings.outgoingPhotoSize = value
        case let .outgoingPhotoQuality(value, _): settings.outgoingPhotoQuality = value
        case let .chatVideoProfile(side, profile, _):
            if side == .front {
                settings.frontChatVideoProfile = profile
            } else {
                settings.rearChatVideoProfile = profile
            }
        case .roundHeader, .storyHeader, .voiceHeader, .callHeader, .galleryHeader, .attachmentPhotoHeader, .attachmentPhotoDescription, .videoHeader, .roundVideoQualityHeader, .roundBitrateDescription, .translationHeader, .quickTranslationDescription, .musicHeader, .appleMusicPlayerUIDescription, .keepAudioInBackgroundDescription, .outgoingPhotoSizeHeader, .outgoingPhotoQualityHeader, .outgoingPhotoDescription, .offlineVoiceQueueDescription, .chatVideoProfileHeader, .chatVideoProfileDescription: return
        }
        version += 1
        changes.set(version)
    }
    // This is a read of advertised device formats only, without starting capture
    // or asking for permission. Recheck against the installed input at runtime.
    let supportedProfiles = KyoChatVideoSide.allCases.map { side in
        let formats = KyoChatVideoProfile.allCases.filter { profile in
            guard let format = profile.format else { return true }
            return PGCameraCaptureSession.kyoSupportsChatVideoProfile(
                PGKyoChatVideoProfile(width: format.width, height: format.height, fps: format.fps),
                position: side.cameraPosition
            )
        }
        return (side, formats)
    }
    let state = combineLatest(context.sharedContext.presentationData, changes.get())
    |> map { presentationData, _ -> (ItemListControllerState, (ItemListNodeState, (KyoMediaSettingsEntry) -> Void)) in
        let data = ItemListPresentationData(presentationData)
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let controller = ItemListControllerState(presentationData: data, title: .text(language.text("Media.CameraCalls", "Camera & Calls", "Камера и звонки")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        var entries: [KyoMediaSettingsEntry] = [.roundHeader]
        entries += KyoRoundCamera.allCases.map { .round($0, $0 == settings.roundCamera) }
        if #available(iOS 13.0, *), AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back) != nil {
            entries.append(.ultraWideRoundCamera(settings.ultraWideRoundCamera))
        }
        entries.append(.preserveRoundZoom(settings.preserveRoundZoom))
        entries.append(.roundBuiltInMicrophone(settings.roundBuiltInMicrophone))
        entries.append(.storyHeader)
        entries += KyoStoryCamera.allCases.map { .story($0, $0 == settings.storyCamera) }
        entries += [.voiceHeader, .voiceBuiltInMicrophone(settings.voiceBuiltInMicrophone), .splitTranscription(settings.splitTranscription), .offlineVoiceQueue(settings.offlineVoiceQueue), .offlineVoiceQueueDescription, .callHeader, .confirmCall(settings.confirmOutgoingCall)]
        entries += [.galleryHeader, .galleryCamera(settings.galleryCamera), .galleryLiveCamera(settings.galleryLiveCameraPreview, settings.galleryCamera), .galleryPhotoHD(settings.galleryPhotoHD), .bottomVideoControls(settings.bottomVideoControls), .combineGalleryMedia(settings.combineGalleryMedia)]
        entries += [.attachmentPhotoHeader, .attachmentPhotoHD(settings.capturedPhotoHD)]
        entries += KyoCapturedPhotoJPEG.allCases.map { .attachmentPhotoJPEG($0, $0 == settings.capturedPhotoJPEG) }
        entries.append(.attachmentPhotoDescription)
        entries += [.videoHeader, .higherVideoQuality(settings.higherVideoQuality), .roundVideoQualityHeader]
        entries += KyoRoundBitrate.allCases.map { .roundBitrate($0, $0 == settings.roundBitrate) }
        entries.append(.roundBitrateDescription)
        entries += [.translationHeader, .quickTranslation(settings.showQuickTranslation), .quickTranslationDescription]
        entries += [.musicHeader, .fullScreenMusic(settings.fullScreenMusicPlayer), .appleMusicPlayerUI(settings.appleMusicPlayerUI), .appleMusicPlayerUIDescription, .keepAudioInBackground(settings.keepAudioPlayingInBackground), .keepAudioInBackgroundDescription]
        entries.append(.outgoingPhotoSizeHeader)
        entries += KyoOutgoingPhotoSize.allCases.map { .outgoingPhotoSize($0, $0 == settings.outgoingPhotoSize) }
        entries.append(.outgoingPhotoQualityHeader)
        entries += KyoOutgoingPhotoQuality.allCases.map { .outgoingPhotoQuality($0, $0 == settings.outgoingPhotoQuality) }
        entries.append(.outgoingPhotoDescription)
        var hasCustomChatVideoProfile = false
        for (side, formats) in supportedProfiles where formats.count > 1 {
            hasCustomChatVideoProfile = true
            let preferred = side == .front ? settings.frontChatVideoProfile : settings.rearChatVideoProfile
            let selected = formats.contains(preferred) ? preferred : .automatic
            entries.append(.chatVideoProfileHeader(side))
            entries += formats.map { .chatVideoProfile(side, $0, $0 == selected) }
        }
        if hasCustomChatVideoProfile {
            entries.append(.chatVideoProfileDescription)
        }
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), update))
    }
    return ItemListController(context: context, state: state)
}
