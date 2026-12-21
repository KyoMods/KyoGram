import UIKit
import AstroSettings
import Display
import TelegramCore
import TelegramPresentationData
import TelegramUIPreferences

extension AstroAppearancePresentation {
    /// This runs once per resolved presentation, not in message layout. The
    /// stock per-chat theme pipeline can still replace the resulting theme.
    func render(_ original: PresentationData, _ reference: PresentationThemeReference, _ native: PresentationThemeSettings) -> PresentationData {
        // Shape is an independent preference: it must also work with the stock palette.
        func explicitPill(_ data: PresentationData) -> PresentationData {
            guard self.options.bubbleShape == .rounded, data.chatBubbleCorners.bubbleMode else { return data }
            var corners = data.chatBubbleCorners
            if let shape = self.options.bubbleShape.corners(preset: self.options.preset) {
                corners.mainRadius = CGFloat(shape.main)
                corners.auxiliaryRadius = CGFloat(shape.auxiliary)
                corners.mergeBubbleCorners = shape.merge
            }
            corners.hasTails = false
            let theme = data.theme.withUpdated(chat: data.theme.chat.withUpdated(roundedMessageBackgrounds: true))
            theme.forceSync = data.theme.forceSync
            theme.starGift = data.theme.starGift
            return data.withUpdated(theme: theme).withChatBubbleCorners(corners)
        }
        guard case .builtin = reference else { return explicitPill(original) }
        let base = original.theme
        let dark = base.overallDarkAppearance
        guard let style = self.options.preset.detailedTheme(dark: dark) else { return explicitPill(original) }
        let color: (UInt32) -> UIColor = { UIColor(rgb: $0) }
        let accent = color(self.options.accent.color(dark: dark) ?? style.accent)
        let onAccent = dark ? UIColor.black : UIColor.white
        let canvas = color(style.wallpaper)
        let foreground = color(style.inputText)
        let secondary = color(style.inputPlaceholder)
        let controls = color(style.inputStroke)
        let panel = color(style.panelFill)
        let input = color(style.inputFill)

        func messageColors(_ old: PresentationThemePartedColors, incoming: Bool, fill: UInt32, text: UInt32, secondary: UInt32, link: UInt32) -> PresentationThemePartedColors {
            let feedback = style.bubbleFeedback(incoming: incoming)
            let fill = color(fill), text = color(text), secondary = color(secondary), link = color(link)
            func bubble(_ component: PresentationThemeBubbleColorComponents) -> PresentationThemeBubbleColorComponents {
                return component.withUpdated(
                    fill: [fill],
                    highlightedFill: color(feedback.highlight),
                    stroke: .clear,
                    reactionInactiveBackground: fill.mixedWith(text, alpha: 0.10),
                    reactionInactiveForeground: text,
                    reactionActiveBackground: text,
                    reactionActiveForeground: fill
                )
            }
            return old.withUpdated(
                bubble: old.bubble.withUpdated(withWallpaper: bubble(old.bubble.withWallpaper), withoutWallpaper: bubble(old.bubble.withoutWallpaper)),
                primaryTextColor: text, secondaryTextColor: secondary, linkTextColor: link,
                linkHighlightColor: link.withAlphaComponent(0.18), accentTextColor: link, accentControlColor: link,
                mediaActiveControlColor: link, mediaInactiveControlColor: secondary, mediaControlInnerBackgroundColor: fill,
                pendingActivityColor: secondary, fileTitleColor: link, fileDescriptionColor: secondary, fileDurationColor: secondary,
                polls: old.polls.withUpdated(radioButton: secondary, radioProgress: link, bar: link, barIconForeground: fill, barPositive: color(feedback.positive), barNegative: color(feedback.negative)),
                textSelectionColor: link.withAlphaComponent(0.2), textSelectionKnobColor: link
            )
        }
        let previousAccent = native.themeSpecificAccentColors[reference.index]
        let explicitWallpaper = native.themeSpecificChatWallpapers[coloredThemeIndex(reference: reference, accentColor: previousAccent)]
            ?? native.themeSpecificChatWallpapers[reference.index] ?? previousAccent?.wallpaper
        // Night mode can inherit a personal photo from the day theme even when
        // the night theme's own wallpaper table has no entry.
        let useCanvas: Bool
        switch original.chatWallpaper {
        case .image: useCanvas = false
        case .file where !original.chatWallpaper.isPattern: useCanvas = false
        default: useCanvas = explicitWallpaper == nil
        }
        let inputPanel = base.chat.inputPanel.withUpdated(
            panelBackgroundColor: panel.withAlphaComponent(base.chat.inputPanel.panelBackgroundColor.cgColor.alpha),
            panelBackgroundColorNoWallpaper: panel.withAlphaComponent(base.chat.inputPanel.panelBackgroundColorNoWallpaper.cgColor.alpha), panelSeparatorColor: controls.withAlphaComponent(0.35),
            panelControlAccentColor: accent, panelControlColor: secondary,
            inputBackgroundColor: input, inputStrokeColor: controls, inputPlaceholderColor: secondary,
            inputTextColor: foreground, inputControlColor: secondary, actionControlFillColor: accent, actionControlForegroundColor: onAccent,
            primaryTextColor: foreground, secondaryTextColor: secondary
        )
        // A detailed preset still styles the app chrome on a bubble-free page.
        // Keep Telegram's plain-page contrast, native message layout and geometry.
        let bubbleMode = original.chatBubbleCorners.bubbleMode
        let chat: PresentationThemeChat
        if bubbleMode {
            let messages = base.chat.message.withUpdated(
                incoming: messageColors(base.chat.message.incoming, incoming: true, fill: style.incomingFill, text: style.incomingText, secondary: style.incomingSecondary, link: style.incomingLink),
                outgoing: messageColors(base.chat.message.outgoing, incoming: false, fill: style.outgoingFill, text: style.outgoingText, secondary: style.outgoingSecondary, link: style.outgoingLink),
                outgoingCheckColor: color(style.outgoingSecondary)
            )
            chat = base.chat.withUpdated(
                defaultWallpaper: useCanvas ? .color(style.wallpaper) : nil, animateMessageColors: false, message: messages,
                inputPanel: inputPanel,
                conversationStyle: self.options.preset == .chatGPT ? .assistant : .messages, roundedMessageBackgrounds: self.options.preset == .chatGPT && self.options.bubbleShape == .preset,
                inheritedBubbleCorners: original.chatBubbleCorners, hasLocalPresetChrome: true
            )
        } else {
            chat = base.chat.withUpdated(inputPanel: inputPanel, hasLocalPresetChrome: true)
        }
        let root = base.rootController.withUpdated(
            tabBar: base.rootController.tabBar.withUpdated(selectedIconColor: accent, selectedTextColor: accent),
            navigationBar: base.rootController.navigationBar.withUpdated(buttonColor: accent, primaryTextColor: foreground, secondaryTextColor: secondary, accentTextColor: accent,
                blurredBackgroundColor: panel.withAlphaComponent(base.rootController.navigationBar.blurredBackgroundColor.cgColor.alpha), opaqueBackgroundColor: panel),
            navigationSearchBar: base.rootController.navigationSearchBar.withUpdated(accentColor: accent, inputFillColor: input, inputTextColor: foreground, inputPlaceholderTextColor: secondary, inputIconColor: secondary)
        )
        let theme = PresentationTheme(name: base.name, index: base.index, referenceTheme: base.referenceTheme, overallDarkAppearance: dark,
            intro: base.intro, passcode: base.passcode, rootController: root, list: base.list.withUpdated(itemAccentColor: accent),
            chatList: base.chatList.withUpdated(backgroundColor: canvas, itemBackgroundColor: canvas, titleColor: foreground, dateTextColor: secondary,
                authorNameColor: foreground, messageTextColor: secondary, checkmarkColor: accent, unreadBadgeActiveBackgroundColor: accent, unreadBadgeActiveTextColor: onAccent),
            chat: chat, actionSheet: base.actionSheet, contextMenu: base.contextMenu, inAppNotification: base.inAppNotification, chart: base.chart, preview: base.preview)
        theme.forceSync = base.forceSync
        theme.starGift = base.starGift
        var result = original.withUpdated(theme: theme)
        guard bubbleMode else { return result }
        if useCanvas { result = result.withUpdated(chatWallpaper: .color(style.wallpaper)) }
        if let corners = self.options.bubbleShape.corners(preset: self.options.preset) {
            var updated = result.chatBubbleCorners
            updated.mainRadius = CGFloat(corners.main)
            updated.auxiliaryRadius = CGFloat(corners.auxiliary)
            updated.mergeBubbleCorners = corners.merge
            result = result.withChatBubbleCorners(updated)
        }
        return explicitPill(result)
    }
}
