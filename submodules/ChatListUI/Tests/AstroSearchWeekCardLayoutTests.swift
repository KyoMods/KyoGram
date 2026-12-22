import Foundation
import XCTest
@testable import ChatListUI

final class AstroSearchWeekCardLayoutTests: XCTestCase {
    private func layout(_ width: CGFloat, rtl: Bool = false, large: Bool = false, dateWidth: CGFloat = 170) -> AstroSearchWeekCardLayout {
        return AstroSearchWeekCardLayout(width: width, clockHeight: large ? 54 : 26, dateHeight: large ? 36 : 17, clockWidth: large ? 168 : 93, dateWidth: dateWidth, weekdayHeight: large ? 25 : 14, numberHeight: large ? 32 : 18, accessibilitySize: large, rightToLeft: rtl)
    }

    func testSevenBalancedDaysAndNoOverlapAcrossWidths() {
        for width in [CGFloat(0), 48, 180, 240, 296, 351, 520] {
            for large in [false, true] {
                for rtl in [false, true] {
                    let card = self.layout(width, rtl: rtl, large: large)
                    XCTAssertFalse(card.clock.intersects(card.date))
                    XCTAssertEqual(card.days.count, 7)
                    for day in card.days {
                        XCTAssertEqual(day.width, card.days[0].width, accuracy: 0.0001)
                        XCTAssertGreaterThanOrEqual(day.minX, -0.0001)
                        XCTAssertLessThanOrEqual(day.maxX, width + 0.0001)
                        XCTAssertGreaterThanOrEqual(day.minY, max(card.date.maxY, card.clock.maxY) + 6)
                        XCTAssertGreaterThanOrEqual(card.height - day.maxY, 8)
                    }
                    for (left, right) in zip(card.days, card.days.dropFirst()) {
                        XCTAssertFalse(left.intersects(right) && left.width > 0)
                    }
                }
            }
        }
    }

    func testNarrowAndAccessibleHeadersStackAndOthersShareOneRow() {
        let compact = self.layout(180)
        let regular = self.layout(320)
        let large = self.layout(520, large: true)
        XCTAssertGreaterThan(compact.date.minY, compact.clock.maxY)
        XCTAssertGreaterThan(large.date.minY, large.clock.maxY)
        XCTAssertLessThan(regular.date.minY, regular.clock.maxY)
        XCTAssertGreaterThan(large.height, regular.height)
    }

    func testLocalizedDateWrapsToWholeRowWhenItCannotFitBesideClock() {
        let compactDate = self.layout(320, dateWidth: 125)
        let longDate = self.layout(320, dateWidth: 218)
        XCTAssertLessThan(compactDate.date.minY, compactDate.clock.maxY)
        XCTAssertGreaterThan(longDate.date.minY, longDate.clock.maxY)
        XCTAssertGreaterThanOrEqual(longDate.date.width, 218)
    }

    func testSearchHeaderLeavesARowAboveTheFiltersBehindTheKeyboard() {
        let cardHeight: CGFloat = 98
        let navBottom: CGFloat = 115
        // Keyboard starts at y=315: the old check counted 200pt and incorrectly showed the card.
        // The last unobstructed pixel is y=261, before the stock results insets.
        XCTAssertFalse(AstroSearchWeekCardLayout.canShow(cardHeight: cardHeight, topInset: navBottom, resultsEnd: 261, filterTop: 267))
        XCTAssertTrue(AstroSearchWeekCardLayout.canShow(cardHeight: cardHeight, topInset: navBottom, resultsEnd: 293, filterTop: 293))
        XCTAssertFalse(AstroSearchWeekCardLayout.canShow(cardHeight: cardHeight, topInset: navBottom, resultsEnd: 293, filterTop: 292))
        XCTAssertTrue(AstroSearchWeekCardLayout.canShow(cardHeight: cardHeight, topInset: navBottom, resultsEnd: 293, filterTop: nil))
    }

    func testRTLReflectsHeaderAndEachLogicalCalendarDay() {
        let width: CGFloat = 351
        let ltr = self.layout(width)
        let rtl = self.layout(width, rtl: true)
        for (lhs, rhs) in zip([ltr.clock, ltr.date] + ltr.days, [rtl.clock, rtl.date] + rtl.days) {
            XCTAssertEqual(lhs.midX + rhs.midX, width, accuracy: 0.0001)
            XCTAssertEqual(lhs.size, rhs.size)
            XCTAssertEqual(lhs.midY, rhs.midY)
        }
    }
}
