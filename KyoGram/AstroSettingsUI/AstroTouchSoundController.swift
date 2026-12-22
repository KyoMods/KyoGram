import Foundation
import UIKit
import AVFoundation
import AudioToolbox
import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore
import TelegramAudio

private final class AstroPreparedTouchSound {
    let file: EngineTempBoxFile
    let id: SystemSoundID

    init?(_ choice: AstroTouchSoundChoice) {
        guard let data = choice.waveData() else { return nil }
        let file = EngineTempBox.shared.tempFile(fileName: "AstroTouch.wav")
        let url = URL(fileURLWithPath: file.path)
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            EngineTempBox.shared.dispose(file)
            return nil
        }

        var soundId: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &soundId) == noErr else {
            EngineTempBox.shared.dispose(file)
            return nil
        }
        // A newly created ID defaults to kAudioServicesPropertyIsUISound = 1:
        // it obeys Sound Effects without forcing playback or needing a writable
        // AudioServices property on this OS.
        self.id = soundId
        self.file = file
    }

    deinit {
        AudioServicesDisposeSystemSoundID(self.id)
        EngineTempBox.shared.dispose(self.file)
    }
}

/// System Sound Services does not configure or activate the application's audio session.
/// These extra guards avoid UI clicks during another audio task or via an unexpected local speaker.
private final class AstroTouchSoundPlayer {
    static let shared = AstroTouchSoundPlayer()
    private var prepared: [AstroTouchSoundChoice: AstroPreparedTouchSound] = [:]
    private var gate = AstroTouchSoundGate()

    func play(_ choice: AstroTouchSoundChoice, requestedAt: TimeInterval) -> AstroTouchSoundResult {
        guard choice != .off else { return .blocked(.disabled) }
        guard Thread.isMainThread, UIApplication.shared.applicationState == .active else { return .blocked(.accountUnavailable) }

        let session = AVAudioSession.sharedInstance()
        func outputRestriction() -> AstroTouchSoundBlock? {
            let outputs = session.currentRoute.outputs
            return AstroTouchSoundBlock.outputRestriction(
                audioIsBusy: session.isOtherAudioPlaying || session.secondaryAudioShouldBeSilencedHint,
                usesBuiltInSpeakerOnly: !outputs.isEmpty && outputs.allSatisfy { $0.portType == .builtInSpeaker }
            )
        }
        if let block = outputRestriction() { return .blocked(block) }
        let sound: AstroPreparedTouchSound
        if let existing = self.prepared[choice] {
            sound = existing
        } else {
            guard let newSound = AstroPreparedTouchSound(choice) else { return .blocked(.soundUnavailable) }
            self.prepared[choice] = newSound
            sound = newSound
        }
        if let block = outputRestriction() { return .blocked(block) }
        guard UIApplication.shared.applicationState == .active else { return .blocked(.accountUnavailable) }
        guard self.gate.admit(requestedAt: requestedAt, now: ProcessInfo.processInfo.systemUptime) else { return .blocked(.stale) }
        AudioServicesPlaySystemSound(sound.id)
        return .submitted
    }
}

private enum AstroTouchSoundResult: Equatable {
    case submitted
    case blocked(AstroTouchSoundBlock)
}

private func astroWithActiveTouchSoundAccount(context: AccountContext, needsIdleAudio: Bool = false, blocked: ((AstroTouchSoundBlock) -> Void)? = nil, action: @escaping () -> Void) {
    let shared = context.sharedContext
    let accountId = context.account.id
    // A native category can retain its previous playback/recording label after
    // deactivation. Observe the actual managed session (including CallKit).
    let audioBusy: Signal<Bool, NoError> = needsIdleAudio ? shared.mediaManager.audioSession.isActive() : .single(false)
    let _ = (combineLatest(shared.activeAccountContexts, shared.appLockContext.isPasscodeLocked, shared.applicationBindings.applicationIsActive, audioBusy)
    |> take(1)
    |> deliverOnMainQueue).startStandalone(next: { accounts, isLocked, isActive, audioBusy in
        guard accounts.primary?.account.id == accountId, !isLocked, isActive,
              UIApplication.shared.applicationState == .active else {
            blocked?(.accountUnavailable)
            return
        }
        guard !audioBusy else {
            blocked?(.audioBusy)
            return
        }
        action()
    })
}

private func astroRequestConfiguredTouchSound(context: AccountContext, completion: ((AstroTouchSoundResult) -> Void)? = nil) {
    let accountId = context.account.id.int64
    let preferences = AstroTouchSoundPreferences()
    let selected = preferences.choice(accountId: accountId)
    guard selected != .off else {
        completion?(.blocked(.disabled))
        return
    }
    let requestedAt = ProcessInfo.processInfo.systemUptime
    astroWithActiveTouchSoundAccount(context: context, needsIdleAudio: true, blocked: { reason in
        completion?(.blocked(reason))
    }) {
        guard preferences.choice(accountId: accountId) == selected else {
            completion?(.blocked(.stale))
            return
        }
        let result = AstroTouchSoundPlayer.shared.play(selected, requestedAt: requestedAt)
        completion?(result)
    }
}

/// Call for explicit UI actions only, never for scrolling, loading, text input, or incoming activity.
public func astroPlayConfiguredTouchSound(context: AccountContext) {
    astroRequestConfiguredTouchSound(context: context)
}

private enum AstroTouchSoundPreviewStatus: Equatable {
    case idle
    case checking
    case result(AstroTouchSoundResult)

    func text(_ language: AstroSettingsLanguage) -> String {
        switch self {
        case .idle: return ""
        case .checking:
            return language.text("TouchSound.PreviewChecking", "Checking sound availability…", "Проверяем, можно ли проиграть звук…")
        case .result(.submitted):
            // System Sound Services does not tell us whether the tone was audible.
            return language.text("TouchSound.PreviewSubmitted", "Sent to iOS. If you hear nothing, check Silent Mode and the system sound volume.", "Звук передан iOS. Если его не слышно, проверьте тихий режим и системную громкость.")
        case .result(.blocked(.audioBusy)):
            return language.text("TouchSound.PreviewAudioBusy", "Sound is skipped while a call, recording, or other audio is active.", "Звук пропускается во время звонка, записи или другого воспроизведения.")
        case .result(.blocked(.nonSpeakerRoute)):
            return language.text("TouchSound.PreviewSpeakerOnly", "Touch sounds only play through the built-in loudspeaker, not headphones or the earpiece.", "Звуки нажатий играют только через встроенный громкий динамик, не через наушники или разговорный динамик.")
        case .result(.blocked(.accountUnavailable)):
            return language.text("TouchSound.PreviewAccountUnavailable", "Open KyoGram in the active, unlocked account to play a sound.", "Откройте KyoGram в активном разблокированном аккаунте, чтобы прослушать звук.")
        case .result(.blocked(.soundUnavailable)):
            return language.text("TouchSound.PreviewUnavailable", "Could not prepare this sound. Try again.", "Не удалось подготовить звук. Попробуйте ещё раз.")
        case .result(.blocked(.disabled)):
            return language.text("TouchSound.PreviewDisabled", "Choose a sound first.", "Сначала выберите звук.")
        case .result(.blocked(.stale)):
            return language.text("TouchSound.PreviewRetry", "Preview expired. Tap again.", "Не успели проиграть звук. Нажмите ещё раз.")
        }
    }
}

private struct AstroTouchSoundActions {
    let setChoice: (AstroTouchSoundChoice) -> Void
    let preview: () -> Void
}

private enum AstroTouchSoundEntry: ItemListNodeEntry {
    case choice(AstroTouchSoundChoice, Bool)
    case preview
    case previewStatus(AstroTouchSoundPreviewStatus)
    case description

    var stableId: Int {
        switch self {
        case let .choice(choice, _): return choice.rawValue
        case .preview: return 100
        case .previewStatus: return 101
        case .description: return 102
        }
    }

    var section: ItemListSectionId { return 0 }
    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let actions = arguments as! AstroTouchSoundActions
        switch self {
        case let .choice(choice, current):
            let title: String
            switch choice {
            case .off: title = language.text("TouchSound.Off", "Off", "Выключено")
            case .softClick: title = language.text("TouchSound.SoftClick", "Soft Click", "Мягкий щелчок")
            case .lowTap: title = language.text("TouchSound.LowTap", "Low Tap", "Глухой стук")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: current, zeroSeparatorInsets: false, sectionId: self.section, action: { actions.setChoice(choice) })
        case .preview:
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: language.text("TouchSound.PreviewSelectedSound", "Preview Selected Sound", "Прослушать выбранный звук"), label: "", sectionId: self.section, style: .blocks, action: actions.preview)
        case let .previewStatus(status):
            return ItemListTextItem(presentationData: presentationData, text: .plain(status.text(language)), sectionId: self.section)
        case .description:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("TouchSound.TapFeedbackDescription", "Plays when you open a chat from the list, tap KyoGram settings, or change chat text size or favorite reactions. Respects system sound settings; silent during calls, recording, and playback.", "Звук при открытии чата из списка, нажатии настроек KyoGram, смене размера текста или избранной реакции. Учитывает системные настройки звука; не играет во время звонка, записи или воспроизведения.")), sectionId: self.section)
        }
    }
}

func astroTouchSoundController(context: AccountContext) -> ViewController {
    let accountId = context.account.id.int64
    let preferences = AstroTouchSoundPreferences()
    let choice = ValuePromise(preferences.choice(accountId: accountId), ignoreRepeated: true)
    let previewStatus = ValuePromise<AstroTouchSoundPreviewStatus>(.idle, ignoreRepeated: true)
    var previewId: UInt = 0
    var choiceRequestId: UInt = 0
    let preview = {
        previewId &+= 1
        let requestId = previewId
        previewStatus.set(.checking)
        var finished = false
        let finish: (AstroTouchSoundResult) -> Void = { result in
            guard requestId == previewId, !finished else { return }
            finished = true
            previewStatus.set(.result(result))
        }
        astroRequestConfiguredTouchSound(context: context, completion: finish)
        // The player already rejects taps older than 350 ms. Never leave an
        // unanswered account/session lookup displayed as a pending preview.
        Queue.mainQueue().after(0.45) {
            finish(.blocked(.stale))
        }
    }
    let actions = AstroTouchSoundActions(setChoice: { value in
        // The account check is asynchronous. A later selection (including Off)
        // must supersede an earlier one even if its callback arrives first.
        choiceRequestId &+= 1
        let requestId = choiceRequestId
        astroWithActiveTouchSoundAccount(context: context) {
            guard requestId == choiceRequestId else { return }
            preferences.set(value, accountId: accountId)
            choice.set(value)
            if value == .off {
                previewId &+= 1
                previewStatus.set(.idle)
            } else {
                preview()
            }
        }
    }, preview: preview)
    let state = combineLatest(context.sharedContext.presentationData, choice.get(), previewStatus.get())
    |> map { presentation, choice, previewStatus -> (ItemListControllerState, (ItemListNodeState, AstroTouchSoundActions)) in
        let data = ItemListPresentationData(presentation)
        let language = AstroSettingsLanguage(strings: presentation.strings)
        var entries = AstroTouchSoundChoice.allCases.map { AstroTouchSoundEntry.choice($0, $0 == choice) }
        if choice != .off {
            entries.append(.preview)
            if previewStatus != .idle { entries.append(.previewStatus(previewStatus)) }
        }
        entries.append(.description)
        return (
            ItemListControllerState(presentationData: data, title: .text(language.text("TouchSound.TouchSounds", "Touch Sounds", "Звуки нажатий")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
            (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), actions)
        )
    }
    return ItemListController(context: context, state: state)
}
