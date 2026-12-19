import AVFoundation
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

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
    case galleryHeader
    case galleryCamera(Bool)
    case galleryLiveCamera(Bool, Bool)
    case callHeader
    case confirmCall(Bool)

    var section: ItemListSectionId {
        switch self {
        case .roundHeader, .round, .preserveRoundZoom, .roundBuiltInMicrophone, .ultraWideRoundCamera: return 0
        case .storyHeader, .story: return 1
        case .voiceHeader, .voiceBuiltInMicrophone, .splitTranscription: return 2
        case .callHeader, .confirmCall: return 3
        case .galleryHeader, .galleryCamera, .galleryLiveCamera: return 4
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
        case .callHeader: return 30
        case .confirmCall: return 31
        case .galleryHeader: return 40
        case .galleryCamera: return 41
        case .galleryLiveCamera: return 42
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
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: .glass, title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.round(value, true)) })
        case let .story(value, selected):
            let title: String
            switch value {
            case .lastUsed: title = "Last Used Camera"
            case .front: title = "Front Camera"
            case .back: title = "Rear Camera"
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: .glass, title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { update(.story(value, true)) })
        case let .preserveRoundZoom(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Keep Zoom When Switching Cameras", value: value, sectionId: self.section, style: .blocks, updated: { update(.preserveRoundZoom($0)) })
        case let .ultraWideRoundCamera(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Use 0.5× Rear Camera When Available", value: value, sectionId: self.section, style: .blocks, updated: { update(.ultraWideRoundCamera($0)) })
        case let .roundBuiltInMicrophone(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Prefer Built-in Microphone", value: value, sectionId: self.section, style: .blocks, updated: { update(.roundBuiltInMicrophone($0)) })
        case let .voiceBuiltInMicrophone(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Prefer Built-in Microphone", value: value, sectionId: self.section, style: .blocks, updated: { update(.voiceBuiltInMicrophone($0)) })
        case let .splitTranscription(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Split Transcripts by Sentence", value: value, sectionId: self.section, style: .blocks, updated: { update(.splitTranscription($0)) })
        case let .galleryCamera(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Show Gallery Camera", value: value, sectionId: self.section, style: .blocks, updated: { update(.galleryCamera($0)) })
        case let .galleryLiveCamera(value, isEnabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Live Camera Preview", value: value, enabled: isEnabled, sectionId: self.section, style: .blocks, updated: { update(.galleryLiveCamera($0, isEnabled)) })
        case let .confirmCall(value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Confirm Before Calling", value: value, sectionId: self.section, style: .blocks, updated: { update(.confirmCall($0)) })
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
        case let .confirmCall(value): settings.confirmOutgoingCall = value
        case let .galleryCamera(value): settings.galleryCamera = value
        case let .galleryLiveCamera(value, _): settings.galleryLiveCameraPreview = value
        case .roundHeader, .storyHeader, .voiceHeader, .callHeader, .galleryHeader: return
        }
        version += 1
        changes.set(version)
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
        entries += [.voiceHeader, .voiceBuiltInMicrophone(settings.voiceBuiltInMicrophone), .splitTranscription(settings.splitTranscription), .callHeader, .confirmCall(settings.confirmOutgoingCall)]
        entries += [.galleryHeader, .galleryCamera(settings.galleryCamera), .galleryLiveCamera(settings.galleryLiveCameraPreview, settings.galleryCamera)]
        return (controller, (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), update))
    }
    return ItemListController(context: context, state: state)
}
