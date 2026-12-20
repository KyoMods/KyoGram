import Foundation

/// Resolved only for locally selected conversation layouts. Per-chat native
/// theme replacements and app extensions use .native without a preference read.
public enum PresentationConversationStyle: Equatable {
    case native, messages, assistant
}

/// Metrics for ordinary text turns only. Telegram still measures the text,
/// avatar, metadata, interactions and failure controls against the remaining width.
public struct PresentationConversationTextLayout {
    public let edgeInset: CGFloat
    public let textHorizontalInset: CGFloat
    public let textVerticalInset: CGFloat
    public let turnSpacing: CGFloat
    public let joinedSpacing: CGFloat
    public let maximumWidth: CGFloat
}

public extension PresentationConversationStyle {
    /// Visual size only; themed controls inherit Telegram's existing touch targets.
    var idleComposerPrimaryDiameter: CGFloat? {
        return self == .assistant ? 34.0 : nil
    }

    func textLayout(incoming: Bool, width: CGFloat) -> PresentationConversationTextLayout? {
        guard width >= 240 else { return nil }
        switch self {
        case .native: return nil
        case .messages:
            return PresentationConversationTextLayout(edgeInset: 7, textHorizontalInset: 12, textVerticalInset: 6,
                turnSpacing: 4, joinedSpacing: 1, maximumWidth: min(520, floor(width * 0.84)))
        case .assistant:
            return PresentationConversationTextLayout(edgeInset: 12, textHorizontalInset: incoming ? 5 : 14, textVerticalInset: incoming ? 7 : 9,
                turnSpacing: 8, joinedSpacing: 4, maximumWidth: incoming ? min(width, 760) : min(540, floor(width * 0.82)))
        }
    }
}
