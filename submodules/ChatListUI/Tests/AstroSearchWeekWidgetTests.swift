import UIKit
import TelegramPresentationData
import XCTest
@testable import ChatListUI

final class AstroSearchWeekWidgetTests: XCTestCase {
    @MainActor
    func testCalendarVisibilityUsesActualRenderedHeaderInsteadOfWorstCaseHeight() {
        let now = Date(timeIntervalSince1970: 1797991200)
        let top: CGFloat = 110
        for language in ["ru", "en", "ar"] {
            let widget = AstroSearchWeekWidget(frame: .zero)
            widget.update(theme: defaultDarkPresentationTheme, languageCode: language, now: now)
            // Measure the actual native widget as search does. A phone-width header
            // fits in a row; the same date and time need two rows in a narrow pane.
            if !widget.traitCollection.preferredContentSizeCategory.isAccessibilityCategory {
                XCTAssertLessThan(widget.preferredHeight(for: 360), widget.preferredHeight(for: 70))
            }
            for width: CGFloat in [70, 180, 360, 520] {
                let boundary = top + widget.preferredHeight(for: width) + AstroSearchWeekCardLayout.spacingAfterCard + 72
                func fits(_ resultEnd: CGFloat, _ filterTop: CGFloat?) -> Bool {
                    AstroSearchWeekWidget.fits(width: width, topInset: top, resultsEnd: resultEnd, filterTop: filterTop, traits: widget.traitCollection, languageCode: language, now: now)
                }
                XCTAssertTrue(fits(boundary, nil), "language=\(language), width=\(width)")
                XCTAssertFalse(fits(boundary - 1, nil))
                XCTAssertFalse(fits(boundary + 100, boundary - 1))
            }
        }
    }
}
