import AstroSettings
import Foundation
import XCTest

final class AstroContactNotesTests: XCTestCase {
    func testNotesAreScopedAndEmptySaveRemovesOnlyOne() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let notes = AstroContactNotes(directory: directory)
        XCTAssertEqual(notes.note(accountId: 1, peerId: 10), "")
        XCTAssertTrue(notes.save("contact A", accountId: 1, peerId: 10))
        XCTAssertTrue(notes.save("contact B", accountId: 1, peerId: 11))
        XCTAssertTrue(notes.save("other account", accountId: 2, peerId: 10))
        XCTAssertEqual(AstroContactNotes(directory: directory).note(accountId: 1, peerId: 10), "contact A")
        XCTAssertTrue(notes.save(" \n", accountId: 1, peerId: 10))
        XCTAssertEqual(notes.note(accountId: 1, peerId: 10), "")
        XCTAssertEqual(notes.note(accountId: 1, peerId: 11), "contact B")
        notes.clear(accountId: 1)
        XCTAssertEqual(notes.note(accountId: 1, peerId: 11), "")
        XCTAssertEqual(notes.note(accountId: 2, peerId: 10), "other account")
    }

    func testQuickPhrasesNormalizeAndStayLocalToAccount() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let phrases = AstroQuickReplies(directory: directory)
        XCTAssertTrue(phrases.save(" Yes \n\nNo\nYes\n", accountId: 1))
        XCTAssertEqual(phrases.phrases(accountId: 1), ["Yes", "No"])
        XCTAssertTrue(phrases.phrases(accountId: 2).isEmpty)
        let tooLong = String(repeating: "а", count: AstroQuickReplies.maxPhraseLength + 1)
        XCTAssertFalse(phrases.save(tooLong, accountId: 1))
        XCTAssertEqual(phrases.phrases(accountId: 1), ["Yes", "No"])
        XCTAssertTrue(phrases.save("", accountId: 1))
        XCTAssertTrue(phrases.phrases(accountId: 1).isEmpty)
    }

    func testComposerMenuAppendReusesTheExistingLineBreak() {
        let phrase = "Привет 👋"
        XCTAssertEqual(AstroQuickReplies.textToAppend(phrase, after: ""), phrase)
        XCTAssertEqual(AstroQuickReplies.textToAppend(phrase, after: "👩🏽‍💻"), "\n" + phrase)
        for ending in ["\n", "\r\n", "\u{2028}", "\n\n"] {
            let draft = "👩🏽‍💻" + ending
            XCTAssertEqual(draft + AstroQuickReplies.textToAppend(phrase, after: draft), draft + phrase)
        }
        // Repeat-text may contain intentional blank lines. Never normalize the source text.
        XCTAssertEqual(AstroQuickReplies.textToAppend("\nA\nB", after: "Draft\n"), "\nA\nB")
        XCTAssertEqual(AstroQuickReplies.textToAppend("", after: "Draft"), "")
    }

    func testSavedPhraseMenuUsesCurrentChatForSingleMessagesAndAlbums() {
        XCTAssertTrue(AstroQuickReplies.permitsComposerInsertion(messagePeerIds: [10], chatPeerId: 10))
        XCTAssertTrue(AstroQuickReplies.permitsComposerInsertion(messagePeerIds: [10, 10, 10], chatPeerId: 10))
        XCTAssertFalse(AstroQuickReplies.permitsComposerInsertion(messagePeerIds: [10, 11], chatPeerId: 10))
        XCTAssertFalse(AstroQuickReplies.permitsComposerInsertion(messagePeerIds: [11], chatPeerId: 10))
        XCTAssertFalse(AstroQuickReplies.permitsComposerInsertion(messagePeerIds: [], chatPeerId: 10))
        XCTAssertFalse(AstroQuickReplies.permitsComposerInsertion(messagePeerIds: [10], chatPeerId: nil))
    }

    func testOversizedWriteDoesNotReplacePreviousNote() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let notes = AstroContactNotes(directory: directory)
        XCTAssertTrue(notes.save("keep", accountId: 1, peerId: 10))
        XCTAssertFalse(notes.save(String(repeating: "а", count: AstroContactNotes.characterLimit + 1), accountId: 1, peerId: 10))
        XCTAssertEqual(notes.note(accountId: 1, peerId: 10), "keep")
    }
}
