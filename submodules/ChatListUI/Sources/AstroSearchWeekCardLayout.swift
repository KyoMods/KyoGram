import Foundation

/// Shared by the search pane's top inset and the widget's frames.
struct AstroSearchWeekCardLayout {
    let clock: CGRect
    let date: CGRect
    let days: [CGRect]
    let height: CGFloat

    static let spacingAfterCard: CGFloat = 8

    /// A calendar should not evict the first chat result when the keyboard leaves limited space.
    static func canShow(cardHeight: CGFloat, topInset: CGFloat, resultsEnd: CGFloat, filterTop: CGFloat?) -> Bool {
        let visibleEnd = min(resultsEnd, filterTop ?? resultsEnd)
        let minimumResultHeight: CGFloat = 72
        return visibleEnd - topInset >= cardHeight + self.spacingAfterCard + minimumResultHeight
    }

    init(width: CGFloat, clockHeight: CGFloat, dateHeight: CGFloat, clockWidth: CGFloat, dateWidth: CGFloat, weekdayHeight: CGFloat, numberHeight: CGFloat, accessibilitySize: Bool, rightToLeft: Bool) {
        let width = max(0, width)
        let inset = min(12, width / 8)
        let contents = width - 2 * inset
        let headerInset = min(4, contents / 8)
        let headerWidth = contents - 2 * headerInset
        let leading = inset + headerInset
        let top: CGFloat = 10
        let headerBottom: CGFloat

        func rect(start: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) -> CGRect {
            return CGRect(x: rightToLeft ? width - start - w : start, y: y, width: w, height: h)
        }

        let gap: CGFloat = 8
        // Use the rendered localized labels instead of a fixed date-width guess.
        if accessibilitySize || clockWidth + gap + dateWidth > headerWidth {
            self.clock = rect(start: leading, y: top, w: headerWidth, h: clockHeight)
            self.date = rect(start: leading, y: self.clock.maxY + 1, w: headerWidth, h: dateHeight)
            headerBottom = self.date.maxY
        } else {
            let headerHeight = max(clockHeight, dateHeight)
            self.clock = rect(start: leading, y: top + floor((headerHeight - clockHeight) / 2), w: clockWidth, h: clockHeight)
            self.date = rect(start: leading + clockWidth + gap, y: top + floor((headerHeight - dateHeight) / 2), w: headerWidth - clockWidth - gap, h: dateHeight)
            headerBottom = top + headerHeight
        }
        let rowTop = headerBottom + 6
        let dayHeight = weekdayHeight + numberHeight + 5
        let column = contents / 7
        let pillWidth = min(48, max(0, column - min(3, column / 8)))
        self.days = (0..<7).map { day in
            rect(start: inset + (CGFloat(day) + 0.5) * column - pillWidth / 2, y: rowTop, w: pillWidth, h: dayHeight)
        }
        self.height = rowTop + dayHeight + 8
    }
}
