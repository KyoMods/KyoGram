import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TextLoadingEffect
import RichTextButtonIcons

/// Draws a pill's label and type badge. Split out of `InstantPageV2ButtonPillView` so a loading
/// shimmer can be inserted *below* the label: a view's own `draw(_:)` output lands in its layer's
/// `contents`, and sublayers always composite above that — a shimmer added to the pill directly
/// would wash over the text instead of sweeping beneath it.
///
/// Non-interactive, so the pill above keeps the tap recognizer and the touch overrides it already
/// had, hit-testing exactly as before.
private final class InstantPageV2ButtonPillContentView: UIView {
    var attachment: InstantPageInlineButtonAttachment
    /// `attachment.labelString` recoloured to the resolved button label colour. The attachment's own
    /// string is baked with the surrounding paragraph colour by `attributedStringForRichText`, which
    /// has no `InstantPageTheme` to resolve a button colour with — so the recolour happens in the
    /// pill, where the theme is available, and lands here.
    var displayLabelString: NSAttributedString
    /// The action's type icon, tinted to match the label, or nil for the actions that have none — see
    /// `richTextButtonIconName`.
    var iconImage: UIImage?
    /// Which placement `iconImage` is drawn at: trailing the label on an inline pill, a corner badge on
    /// a block one. Fixed at init, like the owning pill's own `isInline`.
    private let isInline: Bool

    init(attachment: InstantPageInlineButtonAttachment, isInline: Bool) {
        self.attachment = attachment
        self.displayLabelString = attachment.labelString
        self.isInline = isInline
        super.init(frame: CGRect())

        self.isOpaque = false
        self.backgroundColor = .clear
        self.isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else {
            return
        }
        context.textMatrix = CGAffineTransform(scaleX: 1.0, y: -1.0)
        // Shared with `instantPageButtonEmojiPlacements`, so a pill's emoji can never drift away
        // from the label they sit in.
        context.textPosition = instantPageButtonLabelOrigin(attachment: self.attachment, pillSize: self.bounds.size)
        let line = CTLineCreateWithAttributedString(self.displayLabelString)
        CTLineDraw(line, context)

        // The type icon, as on a bot keyboard button. Drawn after the label so a pill too narrow for
        // both shows the icon rather than losing it under the text — the layout reserves room for it,
        // but a stretched row column can still be tight.
        if let iconImage = self.iconImage {
            let iconFrame: CGRect
            if self.isInline {
                // Trailing the label. An inline pill is the label's ink box plus 2pt, so a corner badge
                // has nowhere to sit; the pill was measured wider to hold this instead.
                iconFrame = instantPageInlineButtonIconFrame(attachment: self.attachment, pillSize: self.bounds.size)
            } else {
                // Top-right badge, overlaying the fill of a 40pt row pill.
                iconFrame = CGRect(
                    origin: CGPoint(
                        x: self.bounds.width - richTextBlockButtonIconInset.x - richTextButtonIconSize.width,
                        y: richTextBlockButtonIconInset.y
                    ),
                    size: richTextButtonIconSize
                )
            }
            iconImage.draw(in: iconFrame)
        }
    }
}

/// A label belongs to its bubble, not to the app's day/night palette. In a day-blue
/// outgoing bubble both the label and the native highlighted tint can be white.
private func chatButtonGlassAppearance(label: UIColor, highlight: UIColor, traits: UITraitCollection, fallbackDark: Bool) -> (dark: Bool, pressedTint: UIColor) {
    func rgba(_ color: UIColor) -> (CGFloat, CGFloat, CGFloat, CGFloat)? {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        return (r, g, b, a)
    }
    func linear(_ component: CGFloat) -> CGFloat {
        let v = min(1, max(0, component))
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    func luminance(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGFloat {
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }
    guard let (r, g, b, _) = rgba(label) else { return (fallbackDark, highlight) }
    let ink = luminance(r, g, b)
    // Pick the material opposite the actual ink. Of black and white, at least
    // one has a contrast ratio above 4.5:1 against any opaque sRGB label.
    let dark = (ink + 0.05) / 0.05 >= 1.05 / (ink + 0.05)
    func keepsContrast(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ alpha: CGFloat) -> Bool {
        // Bound the composed background over ANY underlying material, not just
        // over today's wallpaper. A passing tint retains its native press colour.
        let linearFill = luminance(r, g, b) * alpha
        let lo = min(linearFill, luminance(r * alpha, g * alpha, b * alpha))
        let hi = max(linearFill + (1 - alpha), luminance(r * alpha + (1 - alpha), g * alpha + (1 - alpha), b * alpha + (1 - alpha)))
        return (ink + 0.05) / (hi + 0.05) >= 4.5 || (lo + 0.05) / (ink + 0.05) >= 4.5
    }
    if let (r, g, b, a) = rgba(highlight), keepsContrast(r, g, b, a) {
        return (dark, highlight)
    }
    let pole: CGFloat = dark ? 0 : 1
    let alpha: CGFloat = keepsContrast(pole, pole, pole, 0.85) ? 0.85 : 1
    return (dark, UIColor(white: pole, alpha: alpha))
}

/// One button pill: the rounded fill is the view's own `backgroundColor` + corner radius, and a child
/// `InstantPageV2ButtonPillContentView` paints the pre-laid-out label on top. Used directly for an
/// inline `RichText.textButton` and as the child of a block-level button row.
///
/// The frame is set by the owner (the item view or the row view) — this view never writes its own.
final class InstantPageV2ButtonPillView: UIView {
    // Module-internal: `InstantPageV2View.updateInlineEmoji()` needs the laid-out label to derive
    // its emoji placements.
    private(set) var attachment: InstantPageInlineButtonAttachment
    private var theme: InstantPageTheme
    /// Inline (`RichText.textButton`) vs block-level (`pageBlockButtonRow`). Fixed at init: a pill is
    /// created by exactly one kind of owner and never changes kind.
    private let isInline: Bool
    private var isDisabled: Bool
    private var glassBackdrop: UIVisualEffectView?
    private var glassIsDark: Bool?
    private var isPressed: Bool = false
    /// Owns the label + badge drawing. Kept as a subview rather than drawn by the pill so the loading
    /// shimmer can sit between the fill and the text.
    private let contentView: InstantPageV2ButtonPillContentView
    /// Hosts the `InlineStickerItemLayer`s for custom emoji in this pill's label. Owned and
    /// populated by `InstantPageV2View.updateInlineEmoji()`, which holds the render context.
    ///
    /// Inserted ABOVE `contentView`, which matters twice: the pill's label is painted into the
    /// content view's layer `contents` bitmap and a sublayer composites over it, and the loading
    /// shimmer is deliberately inserted BELOW `contentView`, so an emoji placed there would be
    /// washed by the sweep instead of sitting on top of it.
    let emojiContainerView: UIView = UIView()
    /// Live only while the tapped action is in flight. Nilled at the *start* of the fade-out, so the
    /// upkeep in `updateLoadingEffectLayout` cannot fight the removal animation.
    private var loadingEffectView: TextLoadingEffectView?
    private weak var fadingLoadingEffectView: TextLoadingEffectView?
    private var progressDisposable: MetaDisposable?

    /// Fired on tap with a fresh progress promise. Mirrors `ChatMessageActionButtonNode.pressed`:
    /// the view that was tapped creates the promise and subscribes to it itself, so a loading state
    /// never has to be routed back to a particular button — there is no button identity to key on.
    var onButtonTapped: ((InstantPageButton, Promise<Bool>) -> Void)?

    init(attachment: InstantPageInlineButtonAttachment, theme: InstantPageTheme, isInline: Bool) {
        self.attachment = attachment
        self.theme = theme
        self.isInline = isInline
        self.isDisabled = attachment.button.action == .disabled
        self.contentView = InstantPageV2ButtonPillContentView(attachment: attachment, isInline: isInline)
        super.init(frame: CGRect())

        self.isOpaque = false
        self.addSubview(self.contentView)
        self.emojiContainerView.isUserInteractionEnabled = false
        self.addSubview(self.emojiContainerView)
        self.applyColors()
        self.clipsToBounds = true

        let recognizer = UITapGestureRecognizer(target: self, action: #selector(self.tapped))
        self.addGestureRecognizer(recognizer)
        for name in [UIAccessibility.reduceTransparencyStatusDidChangeNotification, UIAccessibility.darkerSystemColorsStatusDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(self.accessibilityAppearanceChanged), name: name, object: nil)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
        self.progressDisposable?.dispose()
    }

    @objc private func accessibilityAppearanceChanged() {
        self.applyColors()
    }

    func update(attachment: InstantPageInlineButtonAttachment, theme: InstantPageTheme) {
        if self.attachment.button != attachment.button {
            self.isPressed = false
            self.resetProgress()
        }
        self.attachment = attachment
        self.theme = theme
        self.isDisabled = attachment.button.action == .disabled
        self.applyColors()
    }

    /// The colour the label is actually drawn in — `instantPageButtonColors(...)`'s resolution, not
    /// the paragraph colour baked into `attachment.labelString`. Used as an emoji layer's
    /// `dynamicColor`, so a template emoji in a `danger` or disabled pill tints with its text
    /// rather than with the surrounding body copy.
    var resolvedLabelColor: UIColor {
        return instantPageButtonColors(
            self.attachment.button.color,
            theme: self.theme,
            isInline: self.isInline,
            isDisabled: self.isDisabled,
            isLink: self.attachment.button.isLink
        ).label
    }

    private func applyColors() {
        let colors = instantPageButtonColors(self.attachment.button.color, theme: self.theme, isInline: self.isInline, isDisabled: self.isDisabled, isLink: self.attachment.button.isLink)
        if self.isPressed {
            self.backgroundColor = instantPageButtonHighlightedFill(self.attachment.button.color, theme: self.theme, isInline: self.isInline, isLink: self.attachment.button.isLink)
        } else {
            self.backgroundColor = colors.fill
        }
        let button = self.attachment.button
        if !self.isDisabled, button.color == nil, !button.isLink, let tint = self.theme.chatButtonGlassTint?(button),
           !UIAccessibility.isReduceTransparencyEnabled, !UIAccessibility.isDarkerSystemColorsEnabled {
            let backdrop = self.glassBackdrop ?? UIVisualEffectView(effect: nil)
            if self.glassBackdrop == nil {
                backdrop.isUserInteractionEnabled = false
                backdrop.isAccessibilityElement = false
                backdrop.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                backdrop.frame = self.bounds
                self.insertSubview(backdrop, at: 0)
                self.glassBackdrop = backdrop
            }
            let appearance = chatButtonGlassAppearance(label: colors.label, highlight: self.theme.panelHighlightedBackgroundColor, traits: self.traitCollection, fallbackDark: self.theme.type == .dark)
            if self.glassIsDark != appearance.dark {
                backdrop.effect = UIBlurEffect(style: appearance.dark ? .systemThinMaterialDark : .systemThinMaterialLight)
                self.glassIsDark = appearance.dark
            }
            backdrop.contentView.backgroundColor = self.isPressed ? appearance.pressedTint : tint
            self.backgroundColor = .clear
            self.layer.borderColor = colors.label.withAlphaComponent(0.28).cgColor
            self.layer.borderWidth = 0.75
        } else if let backdrop = self.glassBackdrop {
            backdrop.removeFromSuperview()
            self.glassBackdrop = nil
            self.glassIsDark = nil
            self.layer.borderWidth = 0.0
            self.layer.borderColor = nil
        }

        let mutableLabel = self.attachment.labelString.mutableCopy() as! NSMutableAttributedString
        if mutableLabel.length != 0 {
            mutableLabel.addAttribute(.foregroundColor, value: colors.label, range: NSRange(location: 0, length: mutableLabel.length))
        }
        self.contentView.attachment = self.attachment
        self.contentView.displayLabelString = mutableLabel

        // Same colour as the label, so a disabled button's icon dims with its text.
        self.contentView.iconImage = richTextButtonIcon(for: self.attachment.button.action, color: colors.label)
        self.contentView.setNeedsDisplay()

        self.updateLoadingEffectLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.layer.cornerRadius = self.bounds.height / 2.0
        self.contentView.frame = CGRect(origin: CGPoint(), size: self.bounds.size)
        self.emojiContainerView.frame = CGRect(origin: CGPoint(), size: self.bounds.size)
        self.updateLoadingEffectLayout()
    }

    // MARK: - Press handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if !self.isDisabled {
            self.isPressed = true
            self.applyColors()
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        self.isPressed = false
        self.applyColors()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        self.isPressed = false
        self.applyColors()
    }

    @objc func tapped() {
        // A disabled button is inert: a forward stripped its behaviour.
        if self.isDisabled {
            return
        }
        guard let onButtonTapped = self.onButtonTapped else {
            return
        }
        self.resetProgress()
        let binding = MetaDisposable()
        self.progressDisposable = binding
        let progressPromise = Promise<Bool>()
        onButtonTapped(self.attachment.button, progressPromise)
        // The host can replace this button during the callback, before the
        // subscription is installed. Ignore that operation and queued old values.
        guard self.progressDisposable === binding else { return }
        binding.set((progressPromise.get() |> deliverOnMainQueue).startStrict(next: { [weak self, weak binding] isLoading in
            guard let self, let binding, self.progressDisposable === binding else { return }
            self.updateIsLoading(isLoading: isLoading)
        }))
    }

    private func resetProgress() {
        self.progressDisposable?.dispose()
        self.progressDisposable = nil
        self.loadingEffectView?.removeFromSuperview()
        self.loadingEffectView = nil
        self.fadingLoadingEffectView?.removeFromSuperview()
        self.fadingLoadingEffectView = nil
    }

    // MARK: - Loading effect

    /// Mirrors `ChatMessageActionButtonNode.updateIsLoading(isLoading:)`, including the 0.2s fade-out
    /// on the way down.
    private func updateIsLoading(isLoading: Bool) {
        if isLoading {
            if self.loadingEffectView == nil {
                self.fadingLoadingEffectView?.removeFromSuperview()
                self.fadingLoadingEffectView = nil
                let loadingEffectView = TextLoadingEffectView(frame: CGRect())
                self.loadingEffectView = loadingEffectView
                // Below the label, so the sweep passes under the text rather than washing over it.
                self.insertSubview(loadingEffectView, belowSubview: self.contentView)
                self.updateLoadingEffectLayout()
            }
        } else {
            if let loadingEffectView = self.loadingEffectView {
                self.loadingEffectView = nil
                self.fadingLoadingEffectView = loadingEffectView
                loadingEffectView.layer.animateAlpha(from: 1.0, to: 0.0, duration: 0.2, removeOnCompletion: false, completion: { [weak loadingEffectView] _ in
                    loadingEffectView?.removeFromSuperview()
                })
            }
        }
    }

    /// Reapplies the effect's frame, capsule mask and tint. Called on creation, from `layoutSubviews`
    /// (a row column's width follows the row's constrained width, so a pill can be resized
    /// mid-flight) and from `applyColors` (a theme change mid-flight must not strand a stale tint).
    ///
    /// The tint is the pill's own label colour rather than the reference's flat white: a chat action
    /// button sits on a translucent dark blur, but a neutral V2 pill's fill is 0xf3f4f5 in the light
    /// theme, where white would be invisible. `instantPageButtonColors` resolves a colour that
    /// contrasts with the fill by construction.
    ///
    /// `TextLoadingEffectView.update` restarts its animation only when the size actually changes, so
    /// calling this on every layout pass is cheap and does not stutter the sweep.
    private func updateLoadingEffectLayout() {
        guard let loadingEffectView = self.loadingEffectView, self.bounds.width > 0.0, self.bounds.height > 0.0 else {
            return
        }
        let colors = instantPageButtonColors(self.attachment.button.color, theme: self.theme, isInline: self.isInline, isDisabled: self.isDisabled, isLink: self.attachment.button.isLink)
        let effectFrame = CGRect(origin: CGPoint(), size: self.bounds.size)
        loadingEffectView.frame = effectFrame
        loadingEffectView.update(
            color: colors.label,
            alpha: colors.label.brightness > 0.6 ? 0.8 : 0.5,
            rect: effectFrame,
            path: UIBezierPath(roundedRect: effectFrame, cornerRadius: effectFrame.height / 2.0).cgPath
        )
    }
}

/// Item view for an inline `RichText.textButton`.
final class InstantPageV2InlineButtonView: UIView, InstantPageItemView {
    private(set) var item: InstantPageV2InlineButtonItem
    // Module-internal: `InstantPageV2View.updateInlineEmoji()` reaches in to host emoji layers.
    let pillView: InstantPageV2ButtonPillView

    var itemFrame: CGRect { return self.item.frame }

    var onButtonTapped: ((InstantPageButton, Promise<Bool>) -> Void)? {
        didSet {
            self.pillView.onButtonTapped = self.onButtonTapped
        }
    }

    init(item: InstantPageV2InlineButtonItem, theme: InstantPageTheme) {
        self.item = item
        self.pillView = InstantPageV2ButtonPillView(attachment: item.attachment, theme: theme, isInline: true)
        super.init(frame: item.frame)
        self.addSubview(self.pillView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(item: InstantPageV2InlineButtonItem, theme: InstantPageTheme) {
        self.item = item
        self.pillView.update(attachment: item.attachment, theme: theme)
        self.setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.pillView.frame = CGRect(origin: CGPoint(), size: self.bounds.size)
    }
}

/// Item view for a block-level `pageBlockButtonRow`. Positions child pills at the frames the layout
/// chose (which already encode wrapping at 8 per row and equal widths within a row).
final class InstantPageV2ButtonRowView: UIView, InstantPageItemView {
    private(set) var item: InstantPageV2ButtonRowItem
    // Module-internal, see `InstantPageV2InlineButtonView.pillView`.
    var pillViews: [InstantPageV2ButtonPillView] = []
    private var theme: InstantPageTheme

    var itemFrame: CGRect { return self.item.frame }

    var onButtonTapped: ((InstantPageButton, Promise<Bool>) -> Void)? {
        didSet {
            for pill in self.pillViews {
                pill.onButtonTapped = self.onButtonTapped
            }
        }
    }

    init(item: InstantPageV2ButtonRowItem, theme: InstantPageTheme) {
        self.item = item
        self.theme = theme
        super.init(frame: item.frame)
        self.rebuild()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(item: InstantPageV2ButtonRowItem, theme: InstantPageTheme) {
        self.item = item
        self.theme = theme
        self.rebuild()
        self.setNeedsLayout()
    }

    /// Reuses pills positionally when the count is unchanged, and recreates them only when it is not.
    ///
    /// The reuse is load-bearing, not an optimisation: a pill holds an in-flight loading effect, and
    /// a `.callback` tap updates the message — which relayouts the bubble and calls this. Recreating
    /// would wipe the shimmer the tap had just started. All row pills are built with the same
    /// `isInline: false`, so a positional swap is safe.
    ///
    /// A reused pill keeps its indicator for the same button; replacing the model in the
    /// same slot (including another action with the same title) cancels the old operation's UI.
    private func rebuild() {
        if self.pillViews.count == self.item.buttons.count {
            for (index, pill) in self.pillViews.enumerated() {
                pill.update(attachment: self.item.buttons[index].attachment, theme: self.theme)
                pill.onButtonTapped = self.onButtonTapped
            }
            return
        }

        for pill in self.pillViews {
            pill.removeFromSuperview()
        }
        self.pillViews = self.item.buttons.map { entry in
            let pill = InstantPageV2ButtonPillView(attachment: entry.attachment, theme: self.theme, isInline: false)
            pill.onButtonTapped = self.onButtonTapped
            self.addSubview(pill)
            return pill
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        for (index, pill) in self.pillViews.enumerated() where index < self.item.buttons.count {
            pill.frame = self.item.buttons[index].frame
        }
    }
}
