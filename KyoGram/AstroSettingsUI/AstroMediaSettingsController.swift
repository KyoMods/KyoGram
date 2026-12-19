import AVFoundation
import LegacyComponents // ASTROGRAM: query the device used by the stock chat camera.
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

private enum AstroChatVideoSide: CaseIterable {
    case front
    case rear

    var cameraPosition: PGCameraPosition {
        switch self {
        case .front: return PGCameraPositionFront
        case .rear: return PGCameraPositionRear
        }
    }

    var title: String {
        switch self {
        case .front: return "Chat Video Camera: Front"
        case .rear: return "Chat Video Camera: Rear"
        }
    }
}

private enum AstroMediaSettingsEntry: ItemListNodeEntry {
    case roundHeader
    case round(AstroRoundCamera, Bool)
    case preserveRoundZoom(Bool)
    case roundBuiltInMicrophone(Bool)
    case ultraWideRoundCamera(Bool)
    case storyHeader
    case story(AstroStoryCamera, Bool)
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
    case attachmentPhotoJPEG(AstroCapturedPhotoJPEG, Bool)
    case attachmentPhotoDescription
    case outgoingPhotoSizeHeader
    case outgoingPhotoSize(AstroOutgoingPhotoSize, Bool)
    case outgoingPhotoQualityHeader
    case outgoingPhotoQuality(AstroOutgoingPhotoQuality, Bool)
    case outgoingPhotoDescription
    case chatVideoProfileHeader(AstroChatVideoSide)
    case chatVideoProfile(AstroChatVideoSide, AstroChatVideoProfile, Bool)
    case chatVideoProfileDescription
    case roundVideoQualityHeader
    case roundBitrate(AstroRoundBitrate, Bool)
    case roundBitrateDescription
    case bottomVideoControls(Bool)
    case combineGalleryMedia(Bool)
    case musicHeader
    case fullScreenMusic(Bool)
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
        case .musicHeader, .fullScreenMusic: return 9
        case .outgoingPhotoSizeHeader, .outgoingPhotoSize: return 10
        case .outgoingPhotoQualityHeader, .outgoingPhotoQuality, .outgoingPhotoDescription: return 11
        case let .chatVideoProfileHeader(side), let .chatVideoProfile(side, _, _): return side == .front ? 12 : 13
        case .chatVideoProfileDescription: return 13
        }
    }

    var stableId: Int {
        switch self {
        case .roundHeader: return 0
        case let .round(value, _): return 1 + (AstroRoundCamera.allCases.firstIndex(of: value) ?? 0)
        case .preserveRoundZoom: return 8
        case .roundBuiltInMicrophone: return 9
        case .ultraWideRoundCamera: return 7
        case .storyHeader: return 10
        case let .story(value, _): return 11 + (AstroStoryCamera.allCases.firstIndex(of: value) ?? 0)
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
        case let .attachmentPhotoJPEG(value, _): return 52 + (AstroCapturedPhotoJPEG.allCases.firstIndex(of: value) ?? 0)
        case .attachmentPhotoDescription: return 56
        case .videoHeader: return 60
        case .higherVideoQuality: return 61
        case .roundVideoQualityHeader: return 70
        case let .roundBitrate(value, _): return 71 + (AstroRoundBitrate.allCases.firstIndex(of: value) ?? 0)
        case .roundBitrateDescription: return 75
        case .translationHeader: return 80
        case .quickTranslation: return 81
        case .quickTranslationDescription: return 82
        case .musicHeader: return 90
        case .fullScreenMusic: return 91
        case .outgoingPhotoSizeHeader: return 100
        case let .outgoingPhotoSize(value, _): return 101 + (AstroOutgoingPhotoSize.allCases.firstIndex(of: value) ?? 0)
        case .outgoingPhotoQualityHeader: return 110
        case let .outgoingPhotoQuality(value, _): return 111 + (AstroOutgoingPhotoQuality.allCases.firstIndex(of: value) ?? 0)
        case .outgoingPhotoDescription: return 115
        case let .chatVideoProfileHeader(side): return side == .front ? 120 : 130
        case let .chatVideoProfile(side, profile, _):
            return (side == .front ? 121 : 131) + (AstroChatVideoProfile.allCases.firstIndex(of: profile) ?? 0)
        case .chatVideoProfileDescription: return 136
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let update = arguments as! (AstroMediaSettingsEntry) -> Void
        switch self {
        case .roundHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Video Message Camera", sectionId: self.section)
        case .storyHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Story Camera", sectionId: self.section)
        case .voiceHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Voice Messages", sectionId: self.section)
        case .galleryHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Attachment Gallery", sectionId: self.section)
        case .callHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Calls", sectionId: self.section)
        case let .round(value, selected):
            let title: String
            switch value {
            case .front: title = "Front Camera"
            case .back: title = "Rear Camera"
            case .lastUsed: title = "Last Used Camera"
            case .ask: title = "Ask Each Time"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.round(value, true)) })
        case let .story(value, selected):
            let title: String
            switch value {
            case .lastUsed: title = "Last Used Camera"
            case .front: title = "Front Camera"
            case .back: title = "Rear Camera"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.story(value, true)) })
        case let .preserveRoundZoom(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Keep Zoom When Switching Cameras", value: value, sectionId: self.section, style: .blocks, updated: { update(.preserveRoundZoom($0)) })
        case let .ultraWideRoundCamera(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Use 0.5× Rear Camera When Available", value: value, sectionId: self.section, style: .blocks, updated: { update(.ultraWideRoundCamera($0)) })
        case let .roundBuiltInMicrophone(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Prefer Built-in Microphone", value: value, sectionId: self.section, style: .blocks, updated: { update(.roundBuiltInMicrophone($0)) })
        case let .voiceBuiltInMicrophone(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Prefer Built-in Microphone", value: value, sectionId: self.section, style: .blocks, updated: { update(.voiceBuiltInMicrophone($0)) })
        case let .offlineVoiceQueue(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Queue Downloaded Voice and Video Messages", value: value, sectionId: self.section, style: .blocks, updated: { update(.offlineVoiceQueue($0)) })
        case .offlineVoiceQueueDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Continue with downloaded messages in this chat. No next clip is downloaded. Tapping an undownloaded clip still opens it normally without starting a queue."), sectionId: self.section)
        case let .splitTranscription(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Split Transcripts by Sentence", value: value, sectionId: self.section, style: .blocks, updated: { update(.splitTranscription($0)) })
        case let .galleryCamera(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Show Gallery Camera", value: value, sectionId: self.section, style: .blocks, updated: { update(.galleryCamera($0)) })
        case let .galleryLiveCamera(value, isEnabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Live Camera Preview", value: value, enabled: isEnabled, sectionId: self.section, style: .blocks, updated: { update(.galleryLiveCamera($0, isEnabled)) })
        case let .galleryPhotoHD(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Default to HD for Photos", value: value, sectionId: self.section, style: .blocks, updated: { update(.galleryPhotoHD($0)) })
        case .attachmentPhotoHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Chat Camera Photos", sectionId: self.section)
        case let .attachmentPhotoHD(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Default to HD for Captured Photos", value: value, sectionId: self.section, style: .blocks, updated: { update(.attachmentPhotoHD($0)) })
        case let .attachmentPhotoJPEG(value, selected):
            let title: String
            switch value {
            case .compact: title = "Compact JPEG"
            case .standard: title = "Standard JPEG"
            case .maximum: title = "Maximum-quality JPEG"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.attachmentPhotoJPEG(value, true)) })
        case .attachmentPhotoDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("JPEG quality controls the original captured photo. Telegram can still resize or recompress it when sending."), sectionId: self.section)
        case .roundVideoQualityHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Video Message Recording Quality", sectionId: self.section)
        case let .roundBitrate(value, selected):
            let title: String
            switch value {
            case .compact: title = "Compact (0.75 Mbps)"
            case .standard: title = "Automatic Bitrate"
            case .high: title = "High (1.8 Mbps)"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.roundBitrate(value, true)) })
        case .roundBitrateDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Changes the recorded video. Trimming a clip may re-encode it at a different bitrate."), sectionId: self.section)
        case let .combineGalleryMedia(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Browse Photos, Videos and GIFs Together", value: value, sectionId: self.section, style: .blocks, updated: { update(.combineGalleryMedia($0)) })
        case let .bottomVideoControls(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Video Controls Near Bottom", value: value, sectionId: self.section, style: .blocks, updated: { update(.bottomVideoControls($0)) })
        case .translationHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Chat Translation", sectionId: self.section)
        case let .quickTranslation(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Quick Translate Button", value: value, sectionId: self.section, style: .blocks, updated: { update(.quickTranslation($0)) })
        case let .chatVideoProfileHeader(side):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: side.title, sectionId: self.section)
        case let .chatVideoProfile(side, profile, selected):
            let title = profile.format.map { "\($0.height)p · \($0.fps) FPS" } ?? "Automatic"
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.chatVideoProfile(side, profile, true)) })
        case .chatVideoProfileDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Applies to new videos recorded in the chat camera. Unsupported formats fall back to Automatic. Telegram may resize a video when sending it."), sectionId: self.section)
        case .outgoingPhotoSizeHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Sent Photos: Maximum Size", sectionId: self.section)
        case let .outgoingPhotoSize(value, selected):
            let title = value.maximumSide.map { "\($0) px on the longest side" } ?? "Telegram Default"
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.outgoingPhotoSize(value, true)) })
        case .outgoingPhotoQualityHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Sent Photos: JPEG Quality", sectionId: self.section)
        case let .outgoingPhotoQuality(value, selected):
            let title = value.jpegPercentage.map { "\($0)%" } ?? "Telegram Default"
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.outgoingPhotoQuality(value, true)) })
        case .outgoingPhotoDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Changes ordinary photos selected from Photos or taken in chat before uploading. HD, files and protected photos keep their usual behavior."), sectionId: self.section)
        case .musicHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Music", sectionId: self.section)
        case let .fullScreenMusic(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Full-Screen Music Player", value: value, sectionId: self.section, style: .blocks, updated: { update(.fullScreenMusic($0)) })
        case .quickTranslationDescription:
            return ItemListTextItem(presentationData: presentationData, text: .plain("Opens Telegram or iOS translation for eligible incoming text when you tap Translate. No text is sent automatically."), sectionId: self.section)
        case .videoHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Ordinary Videos", sectionId: self.section)
        case let .higherVideoQuality(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Higher Quality by Default", value: value, sectionId: self.section, style: .blocks, updated: { update(.higherVideoQuality($0)) })
        case let .confirmCall(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: "Confirm Before Calling", value: value, sectionId: self.section, style: .blocks, updated: { update(.confirmCall($0)) })
        }
    }
}

func astroMediaSettingsController(context: AccountContext) -> ViewController {
    let settings = AstroMediaSettings()
    let changes = ValuePromise<Int>(0)
    var version = 0
    let update: (AstroMediaSettingsEntry) -> Void = { entry in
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
        case let .outgoingPhotoSize(value, _): settings.outgoingPhotoSize = value
        case let .outgoingPhotoQuality(value, _): settings.outgoingPhotoQuality = value
        case let .chatVideoProfile(side, profile, _):
            if side == .front {
                settings.frontChatVideoProfile = profile
            } else {
                settings.rearChatVideoProfile = profile
            }
        case .roundHeader, .storyHeader, .voiceHeader, .callHeader, .galleryHeader, .attachmentPhotoHeader, .attachmentPhotoDescription, .videoHeader, .roundVideoQualityHeader, .roundBitrateDescription, .translationHeader, .quickTranslationDescription, .musicHeader, .outgoingPhotoSizeHeader, .outgoingPhotoQualityHeader, .outgoingPhotoDescription, .offlineVoiceQueueDescription, .chatVideoProfileHeader, .chatVideoProfileDescription: return
        }
        version += 1
        changes.set(version)
    }
    // This is a read of advertised device formats only, without starting capture
    // or asking for permission. Recheck against the installed input at runtime.
    let supportedProfiles = AstroChatVideoSide.allCases.map { side in
        let formats = AstroChatVideoProfile.allCases.filter { profile in
            guard let format = profile.format else { return true }
            return PGCameraCaptureSession.astroSupportsChatVideoProfile(
                PGAstroChatVideoProfile(width: format.width, height: format.height, fps: format.fps),
                position: side.cameraPosition
            )
        }
        return (side, formats)
    }
    let state = combineLatest(context.sharedContext.presentationData, changes.get())
    |> map { presentationData, _ -> (ItemListControllerState, (ItemListNodeState, (AstroMediaSettingsEntry) -> Void)) in
        let data = ItemListPresentationData(presentationData)
        let controller = ItemListControllerState(presentationData: data, title: .text("Camera & Calls"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        var entries: [AstroMediaSettingsEntry] = [.roundHeader]
        entries += AstroRoundCamera.allCases.map { .round($0, $0 == settings.roundCamera) }
        if #available(iOS 13.0, *), AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back) != nil {
            entries.append(.ultraWideRoundCamera(settings.ultraWideRoundCamera))
        }
        entries.append(.preserveRoundZoom(settings.preserveRoundZoom))
        entries.append(.roundBuiltInMicrophone(settings.roundBuiltInMicrophone))
        entries.append(.storyHeader)
        entries += AstroStoryCamera.allCases.map { .story($0, $0 == settings.storyCamera) }
        entries += [.voiceHeader, .voiceBuiltInMicrophone(settings.voiceBuiltInMicrophone), .splitTranscription(settings.splitTranscription), .offlineVoiceQueue(settings.offlineVoiceQueue), .offlineVoiceQueueDescription, .callHeader, .confirmCall(settings.confirmOutgoingCall)]
        entries += [.galleryHeader, .galleryCamera(settings.galleryCamera), .galleryLiveCamera(settings.galleryLiveCameraPreview, settings.galleryCamera), .galleryPhotoHD(settings.galleryPhotoHD), .bottomVideoControls(settings.bottomVideoControls), .combineGalleryMedia(settings.combineGalleryMedia)]
        entries += [.attachmentPhotoHeader, .attachmentPhotoHD(settings.capturedPhotoHD)]
        entries += AstroCapturedPhotoJPEG.allCases.map { .attachmentPhotoJPEG($0, $0 == settings.capturedPhotoJPEG) }
        entries.append(.attachmentPhotoDescription)
        entries += [.videoHeader, .higherVideoQuality(settings.higherVideoQuality), .roundVideoQualityHeader]
        entries += AstroRoundBitrate.allCases.map { .roundBitrate($0, $0 == settings.roundBitrate) }
        entries.append(.roundBitrateDescription)
        entries += [.translationHeader, .quickTranslation(settings.showQuickTranslation), .quickTranslationDescription]
        entries += [.musicHeader, .fullScreenMusic(settings.fullScreenMusicPlayer)]
        entries.append(.outgoingPhotoSizeHeader)
        entries += AstroOutgoingPhotoSize.allCases.map { .outgoingPhotoSize($0, $0 == settings.outgoingPhotoSize) }
        entries.append(.outgoingPhotoQualityHeader)
        entries += AstroOutgoingPhotoQuality.allCases.map { .outgoingPhotoQuality($0, $0 == settings.outgoingPhotoQuality) }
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
