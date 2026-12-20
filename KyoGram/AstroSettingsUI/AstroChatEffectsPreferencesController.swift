import AccountContext
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroChatEffectsArguments {
    let setEffect: (AstroChatEffect, Bool) -> Void
    let setGlass: (AstroInlineButtonGlass) -> Void
}

private enum AstroChatEffectEntry: ItemListNodeEntry {
    case effect(AstroChatEffect, Bool)
    case glassHeader
    case glassHelp
    case glass(AstroInlineButtonGlass, Bool)

    var section: ItemListSectionId {
        if case .effect = self { return 0 }
        return 1
    }

    var stableId: Int {
        switch self {
        case .effect(.bubbleGlow, _): return 0
        case .effect(.hideDeleteParticles, _): return 1
        case .effect(.sendLandingPulse, _): return 2
        case .effect(.risingMessageText, _): return 3
        case .effect(.typingWave, _): return 4
        case .effect(.authorMiniAvatar, _): return 5
        case .effect(.wallpaperGlow, _): return 6
        case .effect(.winterWallpaper, _): return 7
        case .effect(.messageGlassTint, _): return 8
        case .glassHeader: return 9
        case .glass(.stock, _): return 10
        case .glass(.system, _): return 11
        case .glass(.tinted, _): return 12
        case .glassHelp: return 13
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let args = arguments as! AstroChatEffectsArguments
        switch self {
        case .glassHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: language.text("ChatEffects.InlineMessageButtons", "INLINE MESSAGE BUTTONS", "Кнопки в сообщениях"), sectionId: self.section)
        case .glassHelp:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("ChatEffects.InlineHelp", "Changes ordinary bot buttons below a message, not links inside its text. Payment, sign-in, permission and specially colored buttons keep their original appearance.", "Меняет обычные кнопки бота под сообщением, но не ссылки в его тексте. Кнопки оплаты, входа, запроса разрешений и кнопки с заданным ботом цветом сохраняют свой вид.")), sectionId: self.section)
        case let .glass(style, selected):
            let title: String
            switch style {
            case .stock: title = language.text("ChatEffects.DefaultButtons", "Default Buttons", "Обычные кнопки")
            case .system: title = language.text("ChatEffects.SystemGlassWhereAvailable", "System Glass Where Available", "Системный эффект стекла, если доступен")
            case .tinted: title = language.text("ChatEffects.AccentTintAndBlur", "Accent Tint and Blur", "Цветной фон с размытием")
            }
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { args.setGlass(style) })
        case let .effect(effect, enabled):
            return self.effectItem(presentationData: presentationData, effect: effect, enabled: enabled, update: args.setEffect)
        }
    }

    private func effectItem(presentationData: ItemListPresentationData, effect: AstroChatEffect, enabled: Bool, update: @escaping (AstroChatEffect, Bool) -> Void) -> ListViewItem {
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let title: String
        let description: String
        switch effect {
        case .bubbleGlow:
            title = language.text("ChatEffects.MessageBubbleGlow", "Message Bubble Glow", "Свечение вокруг сообщений")
            description = language.text("ChatEffects.AddsASubtleThemeColoredHalo", "Adds a subtle theme-colored halo outside chat bubbles. Reopen the chat to refresh the appearance.", "Добавляет мягкое свечение цвета темы вокруг сообщений. Чтобы увидеть изменения, откройте чат заново.")
        case .hideDeleteParticles:
            title = language.text("ChatEffects.TurnOffDeletionParticles", "Turn Off Deletion Particles", "Отключить частицы при удалении")
            description = language.text("ChatEffects.KeepsTheUsualListTransitionInstead", "Keeps the usual list transition instead of the dust effect when a message is removed.", "При удалении сообщение исчезает как обычно, не рассыпаясь в пыль.")
        case .sendLandingPulse:
            title = language.text("ChatEffects.TextSendLandingPulse", "Text Send Landing Pulse", "Пружинящая анимация отправки")
            description = language.text("ChatEffects.AddsATinyBounceAtThe", "Adds a tiny bounce at the end of the animation when you send text from the composer.", "В конце отправки текстовое сообщение слегка пружинит.")
        case .risingMessageText:
            title = language.text("ChatEffects.SlideInNewMessageText", "Slide In New Message Text", "Плавное появление текста")
            description = language.text("ChatEffects.GentlySlidesTheTextIntoIts", "Gently slides the text into its bubble when new messages are animated into the list.", "Текст плавно появляется внутри нового сообщения.")
        case .typingWave:
            title = language.text("ChatEffects.WaveTypingIndicator", "Wave Typing Indicator", "Волна в индикаторе набора")
            description = language.text("ChatEffects.ChangesTheThreeDotsInThe", "Changes the three dots in the chat title to a wave when someone is typing.", "Когда собеседник печатает, три точки в заголовке чата движутся волной.")
        case .authorMiniAvatar:
            title = language.text("ChatEffects.MiniAvatarsByGroupSenderNames", "Mini Avatars by Group Sender Names", "Мини-аватары рядом с именами в группах")
            description = language.text("ChatEffects.ShowsASmallAvatarAlongsideAn", "Shows a small avatar alongside an existing sender name on incoming group messages. It doesn't show an avatar for anonymous or forwarded senders. If Telegram already shows the sender’s avatar, no second one is added.", "Показывает маленький аватар рядом с именем отправителя в группе. Не добавляет аватар анонимным авторам и пересланным сообщениям. Если Telegram уже показывает аватар автора, второй не добавляется.")
        case .wallpaperGlow:
            title = language.text("ChatEffects.AnimateWallpaperGlow", "Animate Wallpaper Glow", "Анимированное свечение фона")
            description = language.text("ChatEffects.AddsASlowGlowBehindMessages", "A slow glow behind messages on any chat wallpaper, including photos and patterns. Motion pauses when the chat is inactive or the device limits effects.", "Мягкое свечение за сообщениями на любых обоях, в том числе с фото и узорами. Анимация приостанавливается вне открытого чата и при ограничении эффектов устройством.")
        case .winterWallpaper:
            title = language.text("ChatEffects.WinterSnowAndStringLights", "Winter Snow and String Lights", "Снег и гирлянда")
            description = language.text("ChatEffects.AddsSubtleSnowAndAString", "Shows snow and a string of lights on any chat wallpaper. Animation pauses when the chat is inactive or the device limits effects.", "Показывает снег и гирлянду поверх любых обоев чата. Анимация приостанавливается вне открытого чата и при ограничении эффектов устройством.")
        case .messageGlassTint:
            title = language.text("ChatEffects.TintTranslucentTextBubbles", "Tint Translucent Text Bubbles", "Оттенок полупрозрачных сообщений")
            description = language.text("ChatEffects.AddsAHintOfYourTheme", "Adds a hint of your theme accent to existing wallpaper-backed text bubbles. Flat bubbles and content stay unchanged; this does not add extra blur.", "Добавляет оттенок темы полупрозрачным текстовым сообщениям на фоне обоев, без дополнительного размытия. Непрозрачные сообщения и их содержимое не меняются.")
        }
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), title: title, text: description, value: enabled, sectionId: self.section, style: .blocks, updated: { update(effect, $0) })
    }
}

func astroChatEffectsPreferencesController(context: AccountContext) -> ViewController {
    let accountId = context.account.id.int64
    let preferences = AstroChatEffectsPreferences.shared
    let read = { () -> [AstroChatEffectEntry] in
        let effects = AstroChatEffect.allCases.map { AstroChatEffectEntry.effect($0, preferences.isEnabled($0, accountId: accountId)) }
        let current = preferences.inlineButtonGlass(accountId: accountId)
        return effects + [.glassHeader] + AstroInlineButtonGlass.allCases.map { .glass($0, current == $0) } + [.glassHelp]
    }
    let entries = ValuePromise(read(), ignoreRepeated: true)
    let args = AstroChatEffectsArguments(setEffect: { effect, enabled in
        preferences.setEnabled(effect, enabled: enabled, accountId: accountId)
        entries.set(read())
    }, setGlass: { style in
        preferences.setInlineButtonGlass(style, accountId: accountId)
        entries.set(read())
    })
    let state = combineLatest(context.sharedContext.presentationData, entries.get())
    |> map { presentation, entries -> (ItemListControllerState, (ItemListNodeState, AstroChatEffectsArguments)) in
        let data = ItemListPresentationData(presentation)
        let language = AstroSettingsLanguage(strings: presentation.strings)
        return (ItemListControllerState(presentationData: data, title: .text(language.text("ChatEffects.ChatEffects", "Chat Effects", "Эффекты в чатах")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), args))
    }
    return ItemListController(context: context, state: state)
}
