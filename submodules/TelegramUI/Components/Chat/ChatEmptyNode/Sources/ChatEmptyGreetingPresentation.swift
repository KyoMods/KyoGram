// Only empty-conversation presentation is in scope. A business owner's editor
// must still preview their intro, and delivered messages never enter this path.
enum ChatEmptyGreetingSurface {
    case conversation
    case businessConversation
    case editorPreview

    func presentation(hideInChats: Bool) -> (card: Bool, attribution: Bool) {
        switch self {
        case .editorPreview: return (true, false)
        case .conversation: return (!hideInChats, false)
        case .businessConversation: return (!hideInChats, !hideInChats)
        }
    }
}
