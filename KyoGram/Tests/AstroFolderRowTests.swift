import MergeLists
import XCTest

final class AstroFolderRowTests: XCTestCase {
    private func rows(_ values: [(String, AstroFolderRow.Kind)]) -> [AstroFolderRow] {
        return values.enumerated().map { index, value in
            return AstroFolderRow(order: index, title: value.0, kind: value.1)
        }
    }

    private func assertTransition(_ old: [AstroFolderRow], _ new: [AstroFolderRow], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Set(old.map(\.stableId)).count, old.count, file: file, line: line)
        XCTAssertEqual(Set(new.map(\.stableId)).count, new.count, file: file, line: line)
        let (removed, inserted, updated) = mergeListsStableWithUpdates(
            leftList: old, rightList: new, isLess: { $0 < $1 }, isEqual: { $0 == $1 }, getId: { $0.stableId }
        )

        var patched = old
        for index in removed.sorted(by: >) { patched.remove(at: index) }
        for (index, item, previous) in inserted {
            if let previous { XCTAssertEqual(old[previous].stableId, item.stableId, file: file, line: line) }
            patched.insert(item, at: index)
        }
        for (index, item, previous) in updated {
            XCTAssertEqual(old[previous].stableId, item.stableId, file: file, line: line)
            patched[index] = item
        }
        XCTAssertEqual(patched, new, file: file, line: line)
    }

    func testAddingOrDeletingFolderPreservesEditorAndGuidanceIdentity() {
        let start: [(String, AstroFolderRow.Kind)] = [
            ("All Accounts", .action("all-accounts", false)), ("Unread", .action("unreadPrivate", false)),
            ("Mentions", .action("mentions", false)), ("Awaiting Reply", .action("awaitingReply", false))
        ]
        let suffix: [(String, AstroFolderRow.Kind)] = [
            ("New folder name", .name("Draft")), ("Create", .action("create", false)),
            ("Help", .info(.localFolderGuidance))
        ]
        let empty = self.rows(start + suffix)
        let populated = self.rows(start + [("Work", .action("folder-uuid", false))] + suffix)
        XCTAssertEqual(empty[4].stableId, populated[5].stableId)
        XCTAssertNotEqual(empty[4].stableId, populated[4].stableId)
        self.assertTransition(empty, populated)
        self.assertTransition(populated, empty)
    }

    func testSmartFolderEmptyStateAndReorderingUseMatchingNodes() {
        let empty = self.rows([("No matching chats", .info(.noMatchingChats)), ("Help", .info(.smartFolderGuidance))])
        let first = self.rows([("Chat one", .action("1", false)), ("Chat two", .action("2", false)), ("Help", .info(.smartFolderGuidance))])
        let reordered = self.rows([("Chat two", .action("2", false)), ("Chat one", .action("1", false)), ("Help", .info(.smartFolderGuidance))])
        self.assertTransition(empty, first)
        self.assertTransition(first, empty)
        self.assertTransition(first, reordered)
        self.assertTransition(reordered, empty)
    }

    func testAccountHeadersUseRecordIDAndNotTheDisplayName() {
        let first = self.rows([("Same name", .info(.accountHeading(1))), ("Same name", .info(.accountHeading(2)))])
        let second = self.rows([("New name", .info(.accountHeading(2))), ("Same name", .info(.accountHeading(1)))])
        XCTAssertNotEqual(first[0].stableId, first[1].stableId)
        XCTAssertEqual(first[1].stableId, second[0].stableId)
        self.assertTransition(first, second)
    }
}
