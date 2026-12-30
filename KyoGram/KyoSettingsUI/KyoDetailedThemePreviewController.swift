import UIKit
import AccountContext
import KyoSettings
import ComponentFlow
import Display
import GlassBackgroundComponent
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

private enum KyoDetailedThemePreviewEntry: ItemListNodeEntry {
    case description(String)
    case sample(KyoDetailedTheme, style: PresentationConversationStyle, dark: Bool, localizedStrings: PresentationStrings, contentSize: String, glassAllowed: Bool)

    var section: ItemListSectionId { Int32(stableId) }

    var stableId: Int {
        switch self {
        case .description: return 0
        case let .sample(_, _, dark, _, _, _): return dark ? 2 : 1
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }

    func item(presentationData data: ItemListPresentationData, arguments: Any) -> ListViewItem {
        switch self {
        case let .description(text):
            return ItemListTextItem(presentationData: data, text: .plain(text), sectionId: section)
        case let .sample(theme, style, dark, localizedStrings, contentSize, glassAllowed):
            return KyoDetailedThemeSampleItem(data: data, theme: theme, style: style, dark: dark, localizedStrings: localizedStrings, contentSize: contentSize, glassAllowed: glassAllowed, section: section)
        }
    }
}

private func kyoDetailedPreviewGlassAllowed() -> Signal<Bool, NoError> {
    return Signal { subscriber in
        let publish = {
            subscriber.putNext(!UIAccessibility.isReduceTransparencyEnabled && !UIAccessibility.isDarkerSystemColorsEnabled)
        }
        let center = NotificationCenter.default
        let notifications = [UIAccessibility.reduceTransparencyStatusDidChangeNotification, UIAccessibility.darkerSystemColorsStatusDidChangeNotification]
        let tokens = notifications.map { name in center.addObserver(forName: name, object: nil, queue: .main) { _ in publish() } }
        Queue.mainQueue().async(publish)
        return ActionDisposable { tokens.forEach { center.removeObserver($0) } }
    }
    |> distinctUntilChanged
}

func kyoDetailedThemePreviewController(context: AccountContext, preset: KyoAppearancePalettePreset, apply: @escaping () -> Void) -> ViewController {
    var submit: (() -> Void)?
    let state = combineLatest(context.sharedContext.presentationData, kyoSettingsContentSize(), kyoDetailedPreviewGlassAllowed())
    |> map { presentation, contentSize, glassAllowed -> (ItemListControllerState, (ItemListNodeState, Void)) in
        let data = ItemListPresentationData(presentation)
        let localizedStrings = presentation.strings
        let language = KyoSettingsLanguage(strings: presentation.strings)
        let title: String
        let style: PresentationConversationStyle
        switch preset {
        case .iMessage: (title, style) = ("iMessage", .messages)
        case .chatGPT: (title, style) = ("ChatGPT", .assistant)
        default: (title, style) = (language.text("ThemePreview.ThemePreview", "Theme Preview", "Предпросмотр темы"), .native)
        }

        let description = language.text("ThemePreview.SampleConversationNothingChangesUntilYou", "Sample conversation. Nothing changes until you tap Apply. A chat's own theme or your appearance and accessibility settings can change its look.", "Это пример переписки. До нажатия «Применить» ничего не изменится. Тема чата, ручные настройки оформления и параметры универсального доступа могут изменить его вид.")
        var entries: [KyoDetailedThemePreviewEntry] = [.description(description)]
        for dark in [false, true] {
            if let theme = preset.detailedTheme(dark: dark) {
                entries.append(.sample(theme, style: style, dark: dark, localizedStrings: localizedStrings, contentSize: contentSize, glassAllowed: glassAllowed))
            }
        }
        let button = ItemListNavigationButton(content: .text(language.text("ThemePreview.Apply", "Apply", "Применить")), style: .bold, enabled: entries.count > 1, action: { submit?() })
        return (
            ItemListControllerState(presentationData: data, title: .text(title), leftNavigationButton: nil, rightNavigationButton: button, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
            (ItemListNodeState(presentationData: data, entries: entries, style: .blocks), ())
        )
    }

    let controller = ItemListController(context: context, state: state)
    submit = { [weak controller] in
        guard let controller, let navigation = controller.navigationController as? NavigationController,
              navigation.topViewController === controller else { return }
        apply()
        _ = navigation.popViewController(animated: true)
    }
    return controller
}

private final class KyoDetailedThemeSampleItem: ListViewItem, ItemListItem {
    let data: ItemListPresentationData
    let theme: KyoDetailedTheme
    let style: PresentationConversationStyle
    let dark: Bool
    let language: KyoSettingsLanguage
    let contentSize: String
    let glassAllowed: Bool
    let sectionId: ItemListSectionId
    let isAlwaysPlain = true
    let requestsNoInset = true
    let approximateHeight: CGFloat = 324

    init(data: ItemListPresentationData, theme: KyoDetailedTheme, style: PresentationConversationStyle, dark: Bool, localizedStrings: PresentationStrings, contentSize: String, glassAllowed: Bool, section: ItemListSectionId) {
        self.data = data
        self.theme = theme
        self.style = style
        self.dark = dark
        self.language = KyoSettingsLanguage(strings: localizedStrings)
        self.contentSize = contentSize
        self.glassAllowed = glassAllowed
        self.sectionId = section
    }

    func nodeConfiguredForParams(async: @escaping (@escaping () -> Void) -> Void, params: ListViewItemLayoutParams, synchronousLoads: Bool, neighbors: ListViewItemNeighbors, completion: @escaping (ListViewItemNode, @escaping () -> (Signal<Void, NoError>?, (ListViewItemApply) -> Void)) -> Void) {
        Queue.mainQueue().async {
            let node = KyoDetailedThemeSampleNode()
            let (layout, apply) = node.layout(self, params: params)
            node.contentSize = layout.contentSize
            node.insets = layout.insets
            completion(node, { (nil, { _ in apply() }) })
        }
    }

    func updateNode(async: @escaping (@escaping () -> Void) -> Void, node: @escaping () -> ListViewItemNode, params: ListViewItemLayoutParams, neighbors: ListViewItemNeighbors, animation: ListViewItemUpdateAnimation, completion: @escaping (ListViewItemNodeLayout, @escaping (ListViewItemApply) -> Void) -> Void) {
        Queue.mainQueue().async {
            guard let node = node() as? KyoDetailedThemeSampleNode else { assertionFailure(); return }
            let (layout, apply) = node.layout(self, params: params)
            completion(layout, { _ in apply() })
        }
    }
}

/// Uses the real chat bubble renderer and preset palette, without a chat, draft or network request.
private final class KyoDetailedThemeSampleNode: ListViewItemNode {
    private final class Bubble {
        let background = UIImageView()
        let text = UILabel()
        let time = UILabel()

        init(in card: UIView) {
            for subview in [background as UIView, text, time] { card.addSubview(subview) }
            text.numberOfLines = 0
            time.textAlignment = .right
            time.isAccessibilityElement = false
        }
    }

    private struct SampleMessage {
        let text: String
        let time: String
        let incoming: Bool
        let neighbors: MessageBubbleImageNeighbors
        let joinedAbove: Bool
    }

    private struct SampleLayout {
        let message: SampleMessage
        let frame: CGRect
        let textFrame: CGRect
        let timeFrame: CGRect
    }

    private final class Surface: UIView {
        private let glass = GlassBackgroundView()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            addSubview(glass)
        }

        required init?(coder: NSCoder) { return nil }

        func update(frame: CGRect, dark: Bool, fill: UIColor, stroke: UIColor, radius: CGFloat, useGlass: Bool) {
            self.frame = frame
            layer.cornerRadius = radius
            if useGlass {
                backgroundColor = .clear
                layer.borderWidth = 0
                glass.isHidden = false
                glass.frame = bounds
                glass.update(size: bounds.size, cornerRadius: radius, isDark: dark, tintColor: .init(kind: .panel), transition: .immediate)
            } else {
                glass.isHidden = true
                backgroundColor = fill
                layer.borderColor = stroke.cgColor
                layer.borderWidth = UIScreenPixel
            }
        }
    }

    private let title = UILabel()
    private let card = UIView()
    private let headerGlass = Surface(frame: .zero)
    private let chatTitle = UILabel()
    private let chatStatus = UILabel()
    private let avatar = UILabel()
    private let down = UIImageView()
    private var bubbles: [Bubble] = []
    private var renderedTheme: KyoDetailedTheme?
    private let composerPanel = UIView()
    private let composer = Surface(frame: .zero)
    private let addPlate = Surface(frame: .zero)
    private let trailingPlate = Surface(frame: .zero)
    private let composerLabel = UILabel()
    private let plus = UIImageView()
    private let trailingAction = UIImageView()

    init() {
        super.init(layerBacked: false)
        view.addSubview(title)
        title.numberOfLines = 0
        title.accessibilityTraits.insert(.header)
        view.addSubview(card)
        card.clipsToBounds = true
        card.layer.cornerRadius = 21
        card.layer.borderWidth = UIScreenPixel
        card.addSubview(headerGlass)
        card.addSubview(chatTitle)
        card.addSubview(chatStatus)
        card.addSubview(avatar)
        card.addSubview(down)
        chatTitle.numberOfLines = 0
        chatStatus.numberOfLines = 0
        avatar.textAlignment = .center
        avatar.clipsToBounds = true
        avatar.isAccessibilityElement = false
        down.contentMode = .scaleAspectFit
        down.isAccessibilityElement = false
        bubbles = (0..<3).map { _ in Bubble(in: self.card) }
        card.addSubview(composerPanel)
        composerPanel.addSubview(composer)
        composerPanel.addSubview(addPlate)
        composerPanel.addSubview(trailingPlate)
        composerPanel.addSubview(composerLabel)
        composerLabel.numberOfLines = 0
        composerPanel.addSubview(plus)
        composerPanel.addSubview(trailingAction)
        for symbol in [plus, trailingAction] {
            symbol.contentMode = .scaleAspectFit
            symbol.isAccessibilityElement = false
        }
    }

    func layout(_ item: KyoDetailedThemeSampleItem, params: ListViewItemLayoutParams) -> (ListViewItemNodeLayout, () -> Void) {
        let theme = item.theme
        let language = item.language
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(rawValue: item.contentSize))
        let base = item.data.fontSize.itemListBaseFontSize
        func font(_ size: CGFloat, _ style: UIFont.TextStyle, _ weight: UIFont.Weight = .regular) -> UIFont {
            return .systemFont(ofSize: max(UIFontMetrics(forTextStyle: style).scaledValue(for: size, compatibleWith: traits), size * base / 17), weight: weight)
        }
        let headingFont = font(17, .headline, .semibold)
        let chatTitleFont = font(item.style == .messages ? 14 : 16, .headline, .semibold)
        let statusFont = font(12, .caption1, .medium)
        let messageFont = font(16, .body)
        let timeFont = font(11, .caption2, .medium)
        let placeholderFont = font(15, .body)
        func textHeight(_ text: String, font: UIFont, width: CGFloat) -> CGFloat {
            ceil((text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil).height)
        }
        func naturalWidth(_ text: String, font: UIFont) -> CGFloat {
            ceil((text as NSString).size(withAttributes: [.font: font]).width)
        }

        let mode = item.dark ? language.text("ThemePreview.Dark", "Dark", "Тёмная") : language.text("ThemePreview.Light", "Light", "Светлая")
        let width = min(520, max(1, params.width - params.leftInset - params.rightInset - 32))
        let x = params.leftInset + (params.width - params.leftInset - params.rightInset - width) / 2
        let headingFrame = CGRect(x: x, y: 8, width: width, height: textHeight(mode, font: headingFont, width: width))
        let wallpaper = UIColor(rgb: theme.wallpaper)
        let incomingFill = UIColor(rgb: theme.incomingFill)
        let outgoingFill = UIColor(rgb: theme.outgoingFill)
        let main = CGFloat(theme.corners.main)
        let auxiliary = theme.corners.merge && main >= 10 ? CGFloat(theme.corners.auxiliary) : main
        let samples: [SampleMessage]
        if item.style == .assistant {
            samples = [
                .init(text: language.text("ThemePreview.ReadyForAWalk", "Ready for a walk?", "Пойдём гулять?"), time: "15:24", incoming: false, neighbors: .extracted, joinedAbove: false),
                .init(text: language.text("ThemePreview.YesTheRainHasStoppedSee", "Yes! The rain has stopped. See you by the bridge.", "Да! Дождь уже закончился. Встретимся у моста."), time: "15:25", incoming: true, neighbors: .extracted, joinedAbove: false),
                .init(text: language.text("ThemePreview.SeeYouSoon", "See you soon!", "До встречи!"), time: "15:25", incoming: false, neighbors: .extracted, joinedAbove: false)
            ]
        } else {
            samples = [
                .init(text: language.text("ThemePreview.ReadyForAWalk", "Ready for a walk?", "Пойдём гулять?"), time: "15:24", incoming: true, neighbors: .none, joinedAbove: false),
                .init(text: language.text("ThemePreview.YesTheRainHasStopped", "Yes! The rain has stopped.", "Да! Дождь уже закончился."), time: "15:25", incoming: false, neighbors: theme.corners.merge ? .top(side: false) : .none, joinedAbove: false),
                .init(text: language.text("ThemePreview.SeeYouByTheBridge", "See you by the bridge.", "Встретимся у моста."), time: "15:25", incoming: false, neighbors: theme.corners.merge ? .bottom : .none, joinedAbove: theme.corners.merge)
            ]
        }
        let rowInset = min(12, width * 0.045)
        let chatTitleText = language.text("ThemePreview.Alex", "Alex", "Саша")
        let chatStatusText = language.text("ThemePreview.SampleChat", "Sample chat", "Пример чата")
        let titlePill = item.style == .messages
        let headerWidth = max(1, width - 2 * rowInset - (titlePill ? 80 : 44))
        let headerTitleWidth = min(max(1, headerWidth - (titlePill ? 28 : 0)), naturalWidth(chatTitleText, font: chatTitleFont) + 1)
        let headerTitleHeight = textHeight(chatTitleText, font: chatTitleFont, width: headerTitleWidth)
        let titleGlassWidth = min(headerWidth, headerTitleWidth + 32)
        let titleGlassHeight = max(26, headerTitleHeight + 4)
        let titleGlassFrame = CGRect(x: (width - titleGlassWidth) / 2, y: 8, width: titleGlassWidth, height: titleGlassHeight)
        let titleFrame = CGRect(x: titlePill ? titleGlassFrame.minX + 9 : rowInset + 2, y: titleGlassFrame.midY - headerTitleHeight / 2, width: headerTitleWidth, height: headerTitleHeight)
        let chevronFrame = CGRect(x: titleFrame.maxX + 3, y: titleGlassFrame.midY - 5, width: 9, height: 10)
        let statusWidth = min(headerWidth, naturalWidth(chatStatusText, font: statusFont) + 1)
        let statusFrame = CGRect(x: titlePill ? (width - statusWidth) / 2 : titleFrame.minX, y: titleGlassFrame.maxY + 2, width: statusWidth, height: textHeight(chatStatusText, font: statusFont, width: statusWidth))
        let avatarFrame = CGRect(x: width - rowInset - 31, y: (statusFrame.maxY + 8 - 31) / 2, width: 31, height: 31)
        var y = statusFrame.maxY + 8
        var sampleLayouts: [SampleLayout] = []
        for sample in samples {
            let metrics = item.style.textLayout(incoming: sample.incoming, width: width)
            y += sample.joinedAbove ? (metrics?.joinedSpacing ?? 2) : (metrics?.turnSpacing ?? 9)
            let edge = metrics?.edgeInset ?? rowInset
            let textInset = metrics?.textHorizontalInset ?? 13
            let textVerticalInset = metrics?.textVerticalInset ?? 7
            let timeWidth = naturalWidth(sample.time, font: timeFont)
            let possibleWidth = max(1, min(width - 2 * edge, metrics?.maximumWidth ?? width * 0.81) - textInset * 2)
            let messageWidth = item.style == .assistant && sample.incoming
                ? possibleWidth
                : min(possibleWidth, max(timeWidth, naturalWidth(sample.text, font: messageFont)) + 1)
            let messageHeight = textHeight(sample.text, font: messageFont, width: messageWidth)
            let timeHeight = textHeight(sample.time, font: timeFont, width: max(messageWidth, timeWidth + 1))
            let bubbleWidth = messageWidth + 2 * textInset
            let bubbleHeight = max(35, messageHeight + timeHeight + textVerticalInset * 2 + 2)
            let bubbleX = sample.incoming ? edge : width - edge - bubbleWidth
            let frame = CGRect(x: bubbleX, y: y, width: bubbleWidth, height: bubbleHeight)
            let textFrame = CGRect(x: bubbleX + textInset, y: y + textVerticalInset, width: messageWidth, height: messageHeight)
            let timeFrame = CGRect(x: bubbleX + textInset, y: textFrame.maxY + 2, width: messageWidth, height: timeHeight)
            sampleLayouts.append(.init(message: sample, frame: frame, textFrame: textFrame, timeFrame: timeFrame))
            y = frame.maxY
        }

        let placeholder = language.text("ThemePreview.Message", "Message", "Сообщение")
        let ordinaryComposer = item.glassAllowed && params.width - params.leftInset - params.rightInset >= 320
        let plusOutside = item.style == .messages || !ordinaryComposer
        let outerInset = max(rowInset, 9)
        let buttonSize: CGFloat = plusOutside ? 40 : 30
        let gap: CGFloat = ordinaryComposer ? 10 : 6
        let capsuleStart = outerInset + (plusOutside ? buttonSize + gap : 0)
        let capsuleWidth = max(1, width - outerInset - capsuleStart - (ordinaryComposer ? 0 : buttonSize + gap))
        let fieldStart: CGFloat = plusOutside ? 14 : 42
        let fieldWidth = max(1, capsuleWidth - fieldStart - (ordinaryComposer ? 41 : 8))
        let composerHeight = max(plusOutside ? 42 : 46, textHeight(placeholder, font: placeholderFont, width: fieldWidth) + 14)
        let panelFrame = CGRect(x: 0, y: y + 11, width: width, height: composerHeight + 16)
        let inputFrame = CGRect(x: capsuleStart, y: 8, width: capsuleWidth, height: composerHeight)
        let addFrame = CGRect(x: plusOutside ? outerInset : inputFrame.minX + 6, y: inputFrame.midY - buttonSize / 2, width: buttonSize, height: buttonSize)
        let plusFrame = addFrame.insetBy(dx: (buttonSize - 20) / 2, dy: (buttonSize - 20) / 2)
        let trailingButtonFrame = CGRect(x: ordinaryComposer ? inputFrame.maxX - 40 : inputFrame.maxX + gap, y: inputFrame.midY - 20, width: 40, height: 40)
        let microphoneFrame = trailingButtonFrame.insetBy(dx: 11, dy: 11)
        let placeholderFrame = CGRect(x: inputFrame.minX + fieldStart, y: inputFrame.minY, width: fieldWidth, height: inputFrame.height)
        let cardFrame = CGRect(x: x, y: headingFrame.maxY + 9, width: width, height: panelFrame.maxY)
        let layout = ListViewItemNodeLayout(contentSize: CGSize(width: params.width, height: cardFrame.maxY + 10), insets: .zero)
        return (layout, { [weak self] in
            guard let self else { return }
            self.title.frame = headingFrame
            self.title.font = headingFont
            self.title.text = mode
            self.title.textColor = item.data.theme.list.itemPrimaryTextColor
            self.card.frame = cardFrame
            self.card.backgroundColor = wallpaper
            self.card.layer.borderColor = item.data.theme.list.itemBlocksSeparatorColor.cgColor
            self.card.overrideUserInterfaceStyle = item.dark ? .dark : .light
            self.headerGlass.isHidden = !titlePill
            if titlePill {
                self.headerGlass.update(frame: titleGlassFrame, dark: item.dark, fill: UIColor(rgb: theme.inputFill), stroke: UIColor(rgb: theme.inputStroke), radius: titleGlassHeight / 2, useGlass: item.glassAllowed)
            }
            self.chatTitle.frame = titleFrame
            self.chatTitle.font = chatTitleFont
            self.chatTitle.text = chatTitleText
            self.chatTitle.textColor = UIColor(rgb: theme.inputText)
            self.chatStatus.frame = statusFrame
            self.chatStatus.font = statusFont
            self.chatStatus.text = chatStatusText
            self.chatStatus.textColor = UIColor(rgb: theme.inputPlaceholder)
            self.avatar.frame = avatarFrame
            self.avatar.layer.cornerRadius = avatarFrame.height / 2
            self.avatar.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .systemFont(ofSize: 14, weight: .semibold), maximumPointSize: 20)
            self.avatar.text = String(chatTitleText.prefix(1))
            self.avatar.textColor = UIColor(rgb: theme.outgoingText)
            self.avatar.backgroundColor = outgoingFill
            self.down.frame = chevronFrame
            self.down.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .semibold))
            self.down.tintColor = UIColor(rgb: theme.inputPlaceholder)
            self.down.isHidden = !titlePill

            let rebuildBubbleImages = self.renderedTheme != theme
            self.renderedTheme = theme
            for (bubble, sampleLayout) in zip(self.bubbles, sampleLayouts) {
                let sample = sampleLayout.message
                bubble.background.frame = sampleLayout.frame
                if rebuildBubbleImages {
                    bubble.background.image = messageBubbleImage(
                        maxCornerRadius: main, minCornerRadius: auxiliary,
                        incoming: sample.incoming, fillColor: sample.incoming ? incomingFill : outgoingFill,
                        strokeColor: .clear, neighbors: sample.neighbors, shadow: nil,
                        wallpaper: .color(theme.wallpaper), knockout: false
                    )
                }
                bubble.text.frame = sampleLayout.textFrame
                bubble.text.font = messageFont
                bubble.text.textColor = UIColor(rgb: sample.incoming ? theme.incomingText : theme.outgoingText)
                bubble.text.text = sample.text
                let sender = sample.incoming ? language.text("ThemePreview.Received", "Received", "Входящее") : language.text("ThemePreview.Sent", "Sent", "Исходящее")
                bubble.text.accessibilityLabel = "\(sender). \(sample.text), \(sample.time)"
                bubble.time.frame = sampleLayout.timeFrame
                bubble.time.font = timeFont
                bubble.time.text = sample.time
                bubble.time.textColor = UIColor(rgb: sample.incoming ? theme.incomingSecondary : theme.outgoingSecondary)
            }

            let inputFill = UIColor(rgb: theme.inputFill)
            let inputStroke = UIColor(rgb: theme.inputStroke)
            let inputInk = UIColor(rgb: theme.inputPlaceholder)
            self.composerPanel.frame = panelFrame
            self.composer.update(frame: inputFrame, dark: item.dark, fill: inputFill, stroke: inputStroke, radius: min(plusOutside ? 22 : 26, inputFrame.height / 2), useGlass: item.glassAllowed)
            self.addPlate.isHidden = !plusOutside
            if plusOutside {
                self.addPlate.update(frame: addFrame, dark: item.dark, fill: inputFill, stroke: inputStroke, radius: addFrame.height / 2, useGlass: item.glassAllowed)
            }
            let primaryDiameter = ordinaryComposer ? item.style.idleComposerPrimaryDiameter : nil
            self.trailingPlate.isHidden = ordinaryComposer && primaryDiameter == nil
            if let primaryDiameter {
                let primaryFrame = CGRect(x: trailingButtonFrame.midX - primaryDiameter / 2, y: trailingButtonFrame.midY - primaryDiameter / 2, width: primaryDiameter, height: primaryDiameter)
                let fill = UIColor(rgb: theme.accent)
                self.trailingPlate.update(frame: primaryFrame, dark: item.dark, fill: fill, stroke: fill, radius: primaryDiameter / 2, useGlass: false)
            } else if !ordinaryComposer {
                self.trailingPlate.update(frame: trailingButtonFrame, dark: item.dark, fill: inputFill, stroke: inputStroke, radius: trailingButtonFrame.height / 2, useGlass: item.glassAllowed)
            }
            self.composerLabel.frame = placeholderFrame
            self.composerLabel.text = placeholder
            self.composerLabel.textColor = inputInk
            self.composerLabel.font = placeholderFont
            self.composerLabel.accessibilityLabel = language.text("ThemePreview.SampleMessageField", "Sample message field", "Пример поля ввода")
            self.plus.frame = plusFrame
            self.plus.image = UIImage(systemName: ordinaryComposer ? "plus" : "paperclip", withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .medium))
            self.plus.tintColor = UIColor(rgb: theme.inputText)
            self.trailingAction.frame = microphoneFrame
            self.trailingAction.image = UIImage(systemName: "mic")
            self.trailingAction.tintColor = primaryDiameter == nil ? inputInk : (item.dark ? .black : .white)
        })
    }
}
