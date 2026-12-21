import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// How the profile's name is broken (F §2.4, Name.swift:52-122): at most two lines, greedy word wrap. A line wider than
/// the window is drawn left-aligned and dissolving instead of with an ellipsis, so a single long word stays on one line;
/// the verifier keeps its room on the first line and the trailing badges on the last line.
public struct ProfileNameLines: Equatable {
    public struct Line: Equatable {
        public var text: String
        public var width: CGFloat

        public init(text: String, width: CGFloat) {
            self.text = text
            self.width = width
        }
    }

    public var lines: [Line]

    public init(lines: [Line]) {
        self.lines = lines
    }

    public static func make(title: String, maxWidth: CGFloat, badgeRoom: CGFloat, leadingBadgeRoom: CGFloat = 0.0, measure: (String) -> CGFloat) -> ProfileNameLines {
        let fullWidth = measure(title)
        if fullWidth + leadingBadgeRoom + badgeRoom <= maxWidth {
            return ProfileNameLines(lines: [Line(text: title, width: fullWidth)])
        }
        let words = title.components(separatedBy: " ")
        if words.count <= 1 {
            return ProfileNameLines(lines: [Line(text: title, width: fullWidth)])
        }
        // Match the first line's actual drawing width; the verifier stays beside it even after wrapping.
        let firstLineWidth = max(0.0, maxWidth - leadingBadgeRoom)
        var firstCount = 1
        while firstCount < words.count, measure(words[0 ..< firstCount + 1].joined(separator: " ")) <= firstLineWidth {
            firstCount += 1
        }
        if firstCount == words.count {
            // Every word fits on one line, but not with the badge: the last word moves down with it.
            firstCount = words.count - 1
        }
        let first = words[0 ..< firstCount].joined(separator: " ")
        let second = words[firstCount...].joined(separator: " ")
        return ProfileNameLines(lines: [Line(text: first, width: measure(first)), Line(text: second, width: measure(second))])
    }
}

/// Where a name line starts when its marks (`leftRoom` before it, `rightRoom` after it, each with its gap) centre with it
/// on `centerX`, as today's header shifts the title by half of each icon.
public func profileNameLineMinX(lineWidth: CGFloat, leftRoom: CGFloat, rightRoom: CGFloat, centerX: CGFloat, centerTextInWindowOfWidth windowWidth: CGFloat? = nil) -> CGFloat {
    // A local name may sit directly under the avatar, if the marks can flank it without clipping.
    if let windowWidth, lineWidth + 2.0 * max(leftRoom, rightRoom) <= windowWidth {
        return centerX - lineWidth / 2.0
    }
    return centerX - (leftRoom + lineWidth + rightRoom) / 2.0 + leftRoom
}
