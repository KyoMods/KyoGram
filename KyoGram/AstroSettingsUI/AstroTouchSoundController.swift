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
        // This is a UI sound, not an alert or media playback. Fail closed if iOS
        // does not accept the setting that respects its Sound Effects preference.
        var isUISound: UInt32 = 1
        guard AudioServicesSetProperty(kAudioServicesPropertyIsUISound, UInt32(MemoryLayout<SystemSoundID>.size), &soundId, UInt32(MemoryLayout<UInt32>.size), &isUISound) == noErr else {
            AudioServicesDisposeSystemSoundID(soundId)
            EngineTempBox.shared.dispose(file)
            return nil
        }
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
    private var lastPlayed: TimeInterval = 0

    func play(_ choice: AstroTouchSoundChoice) {
        guard Thread.isMainThread, choice != .off, UIApplication.shared.applicationState == .active else { return }
        let time = ProcessInfo.processInfo.systemUptime
        guard time - self.lastPlayed >= 0.18 else { return }

        let session = AVAudioSession.sharedInstance()
        func outputIsSuitable() -> Bool {
            let outputs = session.currentRoute.outputs
            return !session.isOtherAudioPlaying && !session.secondaryAudioShouldBeSilencedHint
                && !outputs.isEmpty && outputs.allSatisfy { $0.portType == .builtInSpeaker }
        }
        guard outputIsSuitable() else { return }
        let sound: AstroPreparedTouchSound
        if let existing = self.prepared[choice] {
            sound = existing
        } else {
            guard let newSound = AstroPreparedTouchSound(choice) else { return }
            self.prepared[choice] = newSound
            sound = newSound
        }
        guard outputIsSuitable(), UIApplication.shared.applicationState == .active else { return }
        self.lastPlayed = time
        AudioServicesPlaySystemSound(sound.id)
    }
}

private func astroWithActiveTouchSoundAccount(context: AccountContext, needsIdleAudio: Bool = false, action: @escaping () -> Void) {
    let shared = context.sharedContext
    let accountId = context.account.id
    // A native category can retain its previous playback/recording label after
    // deactivation. Observe the actual managed session (including CallKit).
    let audioBusy: Signal<Bool, NoError> = needsIdleAudio ? shared.mediaManager.audioSession.isActive() : .single(false)
    let _ = (combineLatest(shared.activeAccountContexts, shared.appLockContext.isPasscodeLocked, shared.applicationBindings.applicationIsActive, audioBusy)
    |> take(1)
    |> deliverOnMainQueue).startStandalone(next: { accounts, isLocked, isActive, audioBusy in
        guard accounts.primary?.account.id == accountId, !isLocked, isActive, !audioBusy,
              UIApplication.shared.applicationState == .active else { return }
        action()
    })
}

/// Call only after a successful explicit device-only control tap.
public func astroPlayConfiguredTouchSound(context: AccountContext) {
    let accountId = context.account.id.int64
    let preferences = AstroTouchSoundPreferences()
    guard preferences.choice(accountId: accountId) != .off else { return }
    astroWithActiveTouchSoundAccount(context: context, needsIdleAudio: true) {
        AstroTouchSoundPlayer.shared.play(preferences.choice(accountId: accountId))
    }
}

private struct AstroTouchSoundActions {
    let setChoice: (AstroTouchSoundChoice) -> Void
    let preview: () -> Void
}

private enum AstroTouchSoundEntry: ItemListNodeEntry {
    case choice(AstroTouchSoundChoice, Bool)
    case preview
    case description

    var stableId: Int {
        switch self {
        case let .choice(choice, _): return choice.rawValue
        case .preview: return 100
        case .description: return 101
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
        case .description:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("TouchSound.PlaysWhenYouConfirmALocal", "Plays when you confirm a local chat text-size or favorite-reaction change. Respects system sound settings and stays quiet during recording, media playback, or when an external audio output is in use.", "При смене размера текста или избранной реакции в чате прозвучит короткий сигнал. Громкость зависит от системных настроек. Во время записи, воспроизведения медиа или при подключённом внешнем аудиоустройстве звук не проигрывается.")), sectionId: self.section)
        }
    }
}

func astroTouchSoundController(context: AccountContext) -> ViewController {
    let accountId = context.account.id.int64
    let preferences = AstroTouchSoundPreferences()
    let choice = ValuePromise(preferences.choice(accountId: accountId), ignoreRepeated: true)
    let actions = AstroTouchSoundActions(setChoice: { value in
        astroWithActiveTouchSoundAccount(context: context) {
            preferences.set(value, accountId: accountId)
            choice.set(value)
        }
    }, preview: {
        astroPlayConfiguredTouchSound(context: context)
    })
    let state = combineLatest(context.sharedContext.presentationData, choice.get())
    |> map { presentation, choice -> (ItemListControllerState, (ItemListNodeState, AstroTouchSoundActions)) in
        let data = ItemListPresentationData(presentation)
        let language = AstroSettingsLanguage(strings: presentation.strings)
        var entries = AstroTouchSoundChoice.allCases.map { AstroTouchSoundEntry.choice($0, $0 == choice) }
        if choice != .off { entries.append(.preview) }
        entries.append(.description)
        return (
            ItemListControllerState(presentationData: data, title: .text(language.text("TouchSound.TouchSounds", "Touch Sounds", "Звуки нажатий")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
            (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), actions)
        )
    }
    return ItemListController(context: context, state: state)
}
