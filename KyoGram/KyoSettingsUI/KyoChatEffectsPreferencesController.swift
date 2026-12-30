import AccountContext
import KyoSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit

private struct KyoChatEffectsArguments {
    let setEffect: (KyoChatEffect, Bool) -> Void
    let setGlass: (KyoInlineButtonGlass) -> Void
}

private enum KyoChatEffectEntry: ItemListNodeEntry {
    case effect(KyoChatEffect, Bool)
    case glassHeader
    case glassHelp
    case glass(KyoInlineButtonGlass, Bool)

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
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let args = arguments as! KyoChatEffectsArguments
        switch self {
        case .glassHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: kyoInlineButtonsHeading.display(language), sectionId: self.section)
        case .glassHelp:
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("ChatEffects.InlineHelp", "Changes ordinary bot buttons inside and below messages, not text links. Payment, sign-in, permission and specially colored buttons keep their original appearance.", "Меняет обычные кнопки бота внутри сообщения и под ним, но не ссылки в его тексте. Кнопки оплаты, входа, запроса разрешений и кнопки с заданным ботом цветом сохраняют свой вид.")), sectionId: self.section)
        case let .glass(style, selected):
            let title = style.settingsLabel.display(language)
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, style: .right, checked: selected, zeroSeparatorInsets: false, sectionId: self.section, action: { args.setGlass(style) })
        case let .effect(effect, enabled):
            return self.effectItem(presentationData: presentationData, effect: effect, enabled: enabled, update: args.setEffect)
        }
    }

    private func effectItem(presentationData: ItemListPresentationData, effect: KyoChatEffect, enabled: Bool, update: @escaping (KyoChatEffect, Bool) -> Void) -> ListViewItem {
        let language = KyoSettingsLanguage(strings: presentationData.strings)
        let title = effect.settingsLabel.display(language)
        let description: String
        switch effect {
        case .bubbleGlow:
            description = language.text("ChatEffects.AddsASubtleThemeColoredHalo", "Adds a subtle theme-colored halo outside chat bubbles.", "Добавляет мягкое свечение цвета темы вокруг сообщений.")
        case .hideDeleteParticles:
            description = language.text("ChatEffects.KeepsTheUsualListTransitionInstead", "Keeps the usual list transition instead of the dust effect when a message is removed.", "При удалении сообщение исчезает как обычно, не рассыпаясь в пыль.")
        case .sendLandingPulse:
            description = language.text("ChatEffects.AddsATinyBounceAtThe", "Adds a tiny bounce at the end of the animation when you send text from the composer.", "В конце отправки текстовое сообщение слегка пружинит.")
        case .risingMessageText:
            description = language.text("ChatEffects.GentlySlidesTheTextIntoIts", "Newly typed characters appear smoothly in the composer. Text in new message bubbles also slides in gently.", "Новые символы плавно появляются при наборе в поле ввода. Текст нового сообщения также плавно появляется в пузыре.")
        case .typingWave:
            description = language.text("ChatEffects.ChangesTheThreeDotsInThe", "Changes the three dots in the chat title to a wave when someone is typing.", "Когда собеседник печатает, три точки в заголовке чата движутся волной.")
        case .authorMiniAvatar:
            description = language.text("ChatEffects.ShowsASmallAvatarAlongsideAn", "Shows a small avatar alongside an existing sender name on incoming group messages. It doesn't show an avatar for anonymous or forwarded senders. If Telegram already shows the sender’s avatar, no second one is added.", "Показывает маленький аватар рядом с именем отправителя в группе. Не добавляет аватар анонимным авторам и пересланным сообщениям. Если Telegram уже показывает аватар автора, второй не добавляется.")
        case .wallpaperGlow:
            description = language.text("ChatEffects.AddsASlowGlowBehindMessages", "A slow glow behind messages on any chat wallpaper, including photos and patterns. Motion pauses when the chat is inactive or the device limits effects.", "Мягкое свечение за сообщениями на любых обоях, в том числе с фото и узорами. Анимация приостанавливается вне открытого чата и при ограничении эффектов устройством.")
        case .winterWallpaper:
            description = language.text("ChatEffects.AddsSubtleSnowAndAString", "Shows snow and a string of lights on any chat wallpaper. Animation pauses when the chat is inactive or the device limits effects.", "Показывает снег и гирлянду поверх любых обоев чата. Анимация приостанавливается вне открытого чата и при ограничении эффектов устройством.")
        case .messageGlassTint:
            description = language.text("ChatEffects.AddsAHintOfYourTheme", "Gives text bubbles a frosted background on any chat wallpaper. Photos and videos keep their original appearance.", "Матовое стекло под текстом на любых обоях чата. Фото и видео не меняются.")
        }
        return ItemListSwitchItem(presentationData: presentationData, systemStyle: kyoSettingsSystemStyle(), title: title, text: description, value: enabled, sectionId: self.section, style: .blocks, updated: { update(effect, $0) })
    }
}

func kyoChatEffectsPreferencesController(context: AccountContext) -> ViewController {
    let accountId = context.account.id.int64
    let preferences = KyoChatEffectsPreferences.shared
    let read = { () -> [KyoChatEffectEntry] in
        let effects = KyoChatEffect.allCases.map { KyoChatEffectEntry.effect($0, preferences.isEnabled($0, accountId: accountId)) }
        let current = preferences.inlineButtonGlass(accountId: accountId)
        return effects + [.glassHeader] + KyoInlineButtonGlass.allCases.map { .glass($0, current == $0) } + [.glassHelp]
    }
    let entries = ValuePromise(read(), ignoreRepeated: true)
    let args = KyoChatEffectsArguments(setEffect: { effect, enabled in
        preferences.setEnabled(effect, enabled: enabled, accountId: accountId)
        entries.set(read())
    }, setGlass: { style in
        preferences.setInlineButtonGlass(style, accountId: accountId)
        entries.set(read())
    })
    let state = combineLatest(context.sharedContext.presentationData, entries.get())
    |> map { presentation, entries -> (ItemListControllerState, (ItemListNodeState, KyoChatEffectsArguments)) in
        let data = ItemListPresentationData(presentation)
        let language = KyoSettingsLanguage(strings: presentation.strings)
        return (ItemListControllerState(presentationData: data, title: .text(language.text("ChatEffects.ChatEffects", "Chat Effects", "Эффекты в чатах")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
                (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), args))
    }
    return ItemListController(context: context, state: state)
}
