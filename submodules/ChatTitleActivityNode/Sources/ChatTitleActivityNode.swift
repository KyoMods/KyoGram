import Foundation
import UIKit
import AsyncDisplayKit
import Display

public enum ChatTitleActivityAnimationStyle {
    case none
    case crossfade
    case slide
}

public enum ChatTypingIndicatorStyle: Equatable {
    case standard
    case wave
    case stationary
}

public enum ChatTitleActivityInfoType {
    case online
    case lastSeenTime
    case generic
}

public enum ChatTitleActivityNodeState: Equatable {
    case none
    case info(NSAttributedString, ChatTitleActivityInfoType)
    case typingText(NSAttributedString, UIColor)
    case uploading(NSAttributedString, UIColor)
    case recordingVoice(NSAttributedString, UIColor)
    case recordingVideo(NSAttributedString, UIColor)
    case playingGame(NSAttributedString, UIColor)
    case choosingSticker(NSAttributedString, UIColor)
    case interactingWithEmoji(NSAttributedString, UIColor)
    
    func contentNode(typingStyle: ChatTypingIndicatorStyle) -> ChatTitleActivityContentNode? {
        switch self {
            case .none:
                return nil
            case let .info(text, _):
                return ChatTitleActivityContentNode(text: text)
            case let .typingText(text, color):
                return ChatTypingActivityContentNode(text: text, color: color, style: typingStyle)
            case let .uploading(text, color):
                return ChatUploadingActivityContentNode(text: text, color: color)
            case let .recordingVoice(text, color):
                return ChatRecordingVoiceActivityContentNode(text: text, color: color)
            case let .recordingVideo(text, color):
                return ChatRecordingVideoActivityContentNode(text: text, color: color)
            case let .playingGame(text, color):
                return ChatPlayingActivityContentNode(text: text, color: color)
            case let .choosingSticker(text, color):
                return ChatChoosingStickerActivityContentNode(text: text, color: color)
            case let .interactingWithEmoji(text, _):
                return ChatTitleActivityContentNode(text: text)
        }
    }
    
    public var string: String? {
        if case let .info(text, _) = self {
            return text.string
        }
        return nil
    }
}

public class ChatTitleActivityNode: ASDisplayNode {
    public private(set) var state: ChatTitleActivityNodeState = .none
    private var typingStyle: ChatTypingIndicatorStyle = .standard
    
    private var contentNode: ChatTitleActivityContentNode?
    private var nextContentNode: ChatTitleActivityContentNode?
    
    override public init() {
        super.init()
    }
    
    public func makeCopy() -> ASDisplayNode {
        let node = ASDisplayNode()
        if let contentNode = self.contentNode {
            node.addSubnode(contentNode.makeCopy())
        }
        node.frame = self.frame
        return node
    }
    
    public func transitionToState(_ state: ChatTitleActivityNodeState, animation: ChatTitleActivityAnimationStyle = .crossfade, typingStyle: ChatTypingIndicatorStyle = .standard, completion: @escaping () -> Void = {}) -> Bool {
        let styleChanged: Bool
        if case .typingText = state {
            styleChanged = self.typingStyle != typingStyle
        } else {
            styleChanged = false
        }
        self.typingStyle = typingStyle
        if self.state != state || styleChanged {
            let currentState = self.state
            self.state = state

            let contentNode = state.contentNode(typingStyle: typingStyle)
            if contentNode !== self.contentNode {
                self.transitionToContentNode(contentNode, state: state, fromState: currentState, animation: animation, completion: completion)
            }
            
            return true
        } else {
            completion()
            return false
        }
    }
    
    private func transitionToContentNode(_ node: ChatTitleActivityContentNode?, state: ChatTitleActivityNodeState, fromState: ChatTitleActivityNodeState, animation: ChatTitleActivityAnimationStyle = .crossfade, completion: @escaping () -> Void) {
        if let previousContentNode = self.contentNode {
            // A live subtitle update replaces the visible text immediately. Decide
            // this before choosing the animated path: even animateIn(.none) and
            // animateOut(.none) on these content nodes install an opacity fade.
            var animation = animation
            if case let .info(_, fromType) = fromState, case let .info(_, toType) = state, fromType == toType {
                animation = .none
            }
            if case .typingText = fromState, case .typingText = state {
                animation = .none
            }
            if case .none = animation {
                previousContentNode.removeFromSupernode()
                self.contentNode = node
                if let contentNode = self.contentNode {
                    self.addSubnode(contentNode)
                }
            } else {
                self.contentNode = node
                if let contentNode = self.contentNode {
                    self.addSubnode(contentNode)
                    if self.isNodeLoaded {
                        contentNode.animateIn(from: fromState, style: animation)
                    }
                }
                previousContentNode.animateOut(to: state, style: animation) {
                    previousContentNode.removeFromSupernode()
                }
            }
        } else {
            self.contentNode = node
            if let contentNode = self.contentNode {
                self.addSubnode(contentNode)
            }
        }
    }
    
    public func updateLayout(_ constrainedSize: CGSize, offset: CGFloat = 0.0, alignment: NSTextAlignment) -> CGSize {
        guard let contentSize = self.contentNode?.updateLayout(constrainedSize, offset: offset, alignment: alignment) else {
            return CGSize()
        }
        return contentSize
    }
}
