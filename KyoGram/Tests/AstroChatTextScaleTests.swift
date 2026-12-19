import AstroSettings
import Foundation
import XCTest

final class AstroChatTextScaleTests: XCTestCase {
    func testOffsetsFollowNativeStepsAndStayWithinSupportedSizes() {
        XCTAssertEqual(AstroChatTextScale.smaller.resolvedPointSize(from: 17, respectsAccessibilitySize: false), 16)
        XCTAssertEqual(AstroChatTextScale.larger.resolvedPointSize(from: 17, respectsAccessibilitySize: false), 19)
        XCTAssertEqual(AstroChatTextScale.larger.resolvedPointSize(from: 19, respectsAccessibilitySize: false), 23)
        XCTAssertEqual(AstroChatTextScale.smaller.resolvedPointSize(from: 14, respectsAccessibilitySize: false), 14)
        XCTAssertEqual(AstroChatTextScale.larger.resolvedPointSize(from: 26, respectsAccessibilitySize: false), 26)
        XCTAssertEqual(AstroChatTextScale.larger.resolvedPointSize(from: 34, respectsAccessibilitySize: false), 34)
    }

    func testResetAndAccessibilityInheritExactCurrentAppFont() throws {
        for size in [14, 15, 16, 17, 19, 23, 26] {
            XCTAssertEqual(AstroChatTextScale.inherit.resolvedPointSize(from: size, respectsAccessibilitySize: false), size)
            for style in AstroChatTextScale.allCases {
                XCTAssertEqual(style.resolvedPointSize(from: size, respectsAccessibilitySize: true), size)
            }
        }
        let choice = AstroChatTextScale.smaller
        XCTAssertEqual(try JSONDecoder().decode(AstroChatTextScale.self, from: JSONEncoder().encode(choice)), choice)
    }
}
