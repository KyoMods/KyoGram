import XCTest
@testable import ChatEmptyNode

final class ChatEmptyGreetingPresentationTests: XCTestCase {
    func testOrdinaryChatHidesAndRestoresStickerAndPrompt() {
        let surface = ChatEmptyGreetingSurface.conversation
        XCTAssertTrue(surface.presentation(hideInChats: false).card)
        XCTAssertFalse(surface.presentation(hideInChats: true).card)
        XCTAssertFalse(surface.presentation(hideInChats: false).attribution)
    }

    func testBusinessChatHidesAndRestoresCardAndItsFooterTogether() {
        let surface = ChatEmptyGreetingSurface.businessConversation
        XCTAssertTrue(surface.presentation(hideInChats: false).card)
        XCTAssertTrue(surface.presentation(hideInChats: false).attribution)
        XCTAssertFalse(surface.presentation(hideInChats: true).card)
        XCTAssertFalse(surface.presentation(hideInChats: true).attribution)
    }

    func testEditorPreviewRemainsVisibleEvenWithHiddenConversationGreetings() {
        for hide in [true, false] {
            XCTAssertTrue(ChatEmptyGreetingSurface.editorPreview.presentation(hideInChats: hide).card)
            XCTAssertFalse(ChatEmptyGreetingSurface.editorPreview.presentation(hideInChats: hide).attribution)
        }
    }
}
