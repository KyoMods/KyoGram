import AstroSettings
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest

final class AstroProfilePhotoRingTests: XCTestCase {
    func testOutlineFitsInsidePhotoAtNativeSizeBeforeStoryOrScrollScaling() throws {
        for side: CGFloat in [32, 72, 120] {
            let photo = CGRect(x: 0, y: 0, width: side, height: side)
            let centerline = try XCTUnwrap(AstroProfilePreferences.ownPhotoAccentRingFrame(size: photo.size))
            let painted = centerline.insetBy(dx: -1.25, dy: -1.25)
            XCTAssertTrue(photo.contains(painted))
            XCTAssertEqual(painted.midX, photo.midX)
            XCTAssertEqual(painted.midY, photo.midY)
            XCTAssertGreaterThan(painted.minX, 0)
        }
        XCTAssertNil(AstroProfilePreferences.ownPhotoAccentRingFrame(size: CGSize(width: 31, height: 72)))
        XCTAssertNil(AstroProfilePreferences.ownPhotoAccentRingFrame(size: CGSize(width: CGFloat.infinity, height: 72)))
    }

    func testDecorationRemainsOptInAndRespectsAccessibility() throws {
        let suite = "AstroProfilePhotoRingTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AstroProfilePreferences(defaults: defaults)
        func shows(_ record: Int64 = 10, photo: Bool = true, reduceTransparency: Bool = false, increaseContrast: Bool = false) -> Bool {
            return settings.usesDecoration(.avatarRing, accountRecordId: record, hasExistingContent: photo, reduceTransparency: reduceTransparency, increaseContrast: increaseContrast)
        }
        XCTAssertFalse(shows())
        settings.setDecoration(.avatarRing, enabled: true, accountRecordId: 10)
        XCTAssertTrue(shows())
        XCTAssertFalse(shows(11))
        XCTAssertFalse(shows(photo: false))
        XCTAssertFalse(shows(reduceTransparency: true))
        XCTAssertFalse(shows(increaseContrast: true))
        settings.setDecoration(.avatarRing, enabled: false, accountRecordId: 10)
        XCTAssertFalse(shows())
    }
}
