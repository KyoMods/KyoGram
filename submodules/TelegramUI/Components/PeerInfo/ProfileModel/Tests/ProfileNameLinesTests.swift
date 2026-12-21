import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest
@testable import ProfileModel

final class ProfileNameLinesTests: XCTestCase {
    /// 10 pt per character, spaces included.
    private func measure(_ text: String) -> CGFloat {
        return CGFloat(text.count) * 10.0
    }

    private func texts(_ title: String, maxWidth: CGFloat = 100.0, badgeRoom: CGFloat = 0.0) -> [String] {
        return ProfileNameLines.make(title: title, maxWidth: maxWidth, badgeRoom: badgeRoom, measure: self.measure).lines.map { $0.text }
    }

    func test_fits_oneLine() {
        let lines = ProfileNameLines.make(title: "Peter Isaac", maxWidth: 200.0, badgeRoom: 36.0, measure: self.measure)
        XCTAssertEqual(lines.lines, [ProfileNameLines.Line(text: "Peter Isaac", width: 110.0)])
    }

    func test_tooWide_greedyTwoLines() {
        // "aaaa bbbb cccc" is 140: line 1 takes words while they fit in 100.
        XCTAssertEqual(texts("aaaa bbbb cccc"), ["aaaa bbbb", "cccc"])
    }

    func test_fitsWithoutBadge_butNotWith_lastWordMovesDown() {
        // 90 pt fits 100 alone, not with a 30 pt badge room.
        XCTAssertEqual(texts("aaaa bbbb", badgeRoom: 30.0), ["aaaa", "bbbb"])
    }

    func test_singleLongWord_staysOnOneOverflowingLine() {
        let lines = ProfileNameLines.make(title: "abcdefghijklmnop", maxWidth: 100.0, badgeRoom: 0.0, measure: self.measure)
        XCTAssertEqual(lines.lines, [ProfileNameLines.Line(text: "abcdefghijklmnop", width: 160.0)])
    }

    func test_longFirstWord_takesLineOneAlone() {
        XCTAssertEqual(texts("abcdefghijklmnop qq"), ["abcdefghijklmnop", "qq"])
    }

    func test_localNameCentersWithEnoughRoomForAnAsymmetricMark() {
        let center: CGFloat = 195.0
        XCTAssertEqual(profileNameLineMinX(lineWidth: 80.0, leftRoom: 20.0, rightRoom: 0.0, centerX: center), 165.0)
        XCTAssertEqual(profileNameLineMinX(lineWidth: 80.0, leftRoom: 20.0, rightRoom: 0.0, centerX: center, centerTextInWindowOfWidth: 120.0), 155.0)
        XCTAssertEqual(profileNameLineMinX(lineWidth: 80.0, leftRoom: 0.0, rightRoom: 20.0, centerX: center, centerTextInWindowOfWidth: 120.0), 155.0)
    }

    func test_localNameKeepsNativeGroupCenterWhenItsMarksWouldClip() {
        XCTAssertEqual(profileNameLineMinX(lineWidth: 80.0, leftRoom: 20.0, rightRoom: 0.0, centerX: 195.0, centerTextInWindowOfWidth: 112.0), 165.0)
    }

    func test_verificationMarkKeepsItsRoomOnTheFirstWrappedLine() {
        let lines = ProfileNameLines.make(title: "aaaa bbbb cccc", maxWidth: 100.0,
                                          badgeRoom: 0.0, leadingBadgeRoom: 20.0, measure: self.measure).lines
        XCTAssertEqual(lines.map(\.text), ["aaaa", "bbbb cccc"])
        XCTAssertLessThanOrEqual(lines[0].width, 80.0)
        XCTAssertLessThanOrEqual(lines[1].width, 100.0)
    }

    func test_bothMarksNeedRoomOnOneLineButStayOnSeparateWrappedLines() {
        let lines = ProfileNameLines.make(title: "aaaa bbbb", maxWidth: 120.0,
                                          badgeRoom: 20.0, leadingBadgeRoom: 20.0, measure: self.measure).lines
        XCTAssertEqual(lines.map(\.text), ["aaaa", "bbbb"])
    }

    func test_neverMoreThanTwoLines_restGoesOnLineTwo() {
        XCTAssertEqual(texts("aaaa bbbb cccc dddd eeee ffff"), ["aaaa bbbb", "cccc dddd eeee ffff"])
    }
}
