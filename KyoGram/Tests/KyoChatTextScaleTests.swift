import KyoSettings
import Foundation
import XCTest

final class KyoChatTextScaleTests: XCTestCase {
    func testOffsetsFollowNativeStepsAndStayWithinSupportedSizes() {
        XCTAssertEqual(KyoChatTextScale.smaller.resolvedPointSize(from: 17, respectsAccessibilitySize: false), 16)
        XCTAssertEqual(KyoChatTextScale.larger.resolvedPointSize(from: 17, respectsAccessibilitySize: false), 19)
        XCTAssertEqual(KyoChatTextScale.larger.resolvedPointSize(from: 19, respectsAccessibilitySize: false), 23)
        XCTAssertEqual(KyoChatTextScale.smaller.resolvedPointSize(from: 14, respectsAccessibilitySize: false), 14)
        XCTAssertEqual(KyoChatTextScale.larger.resolvedPointSize(from: 26, respectsAccessibilitySize: false), 26)
        XCTAssertEqual(KyoChatTextScale.larger.resolvedPointSize(from: 34, respectsAccessibilitySize: false), 34)
    }

    func testResetAndAccessibilityInheritExactCurrentAppFont() throws {
        for size in [14, 15, 16, 17, 19, 23, 26] {
            XCTAssertEqual(KyoChatTextScale.inherit.resolvedPointSize(from: size, respectsAccessibilitySize: false), size)
            for style in KyoChatTextScale.allCases {
                XCTAssertEqual(style.resolvedPointSize(from: size, respectsAccessibilitySize: true), size)
            }
        }
        let choice = KyoChatTextScale.smaller
        XCTAssertEqual(try JSONDecoder().decode(KyoChatTextScale.self, from: JSONEncoder().encode(choice)), choice)
    }
}
