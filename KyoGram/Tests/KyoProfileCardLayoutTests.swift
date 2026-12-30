import KyoSettings
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest

final class KyoProfileCardLayoutTests: XCTestCase {
    private func placement(width: CGFloat = 390, safeInset: CGFloat = 0, scroll: CGFloat = 0, available: CGFloat = 284) -> KyoProfileCardLayout.Placement? {
        let photo = CGRect(x: (width - 100) / 2, y: 115 - scroll, width: 100, height: 100)
        return KyoProfileCardLayout.placement(width: width, safeInset: safeInset, navigationBottom: 103, contentOffset: scroll, avatar: photo, detailsBottom: 260 - scroll, availableBottom: available - scroll)
    }

    func testCardStaysBelowNavigationAndAboveExistingActions() throws {
        for width: CGFloat in [375, 390, 430] {
            let frame = try XCTUnwrap(placement(width: width, safeInset: 16)).frame
            XCTAssertGreaterThanOrEqual(frame.minY, 106)
            XCTAssertLessThanOrEqual(frame.maxY, 280)
            XCTAssertEqual(frame.minY, 165, "The portrait overlaps the top edge of the identity card.")
            XCTAssertTrue(frame.contains(CGPoint(x: width / 2, y: 242)))
            XCTAssertEqual(frame.midX, width / 2)
        }
        let tightlyPacked = try XCTUnwrap(placement(available: 234))
        XCTAssertEqual(tightlyPacked.frame.maxY, 230)
    }

    func testInsetsAndScrollingCannotOverlayButtonsOrStickToNavigation() throws {
        let full = try XCTUnwrap(placement(width: 400, safeInset: 20))
        let scrolling = try XCTUnwrap(placement(width: 400, safeInset: 20, scroll: 18))
        XCTAssertEqual(full.frame.minX, 20)
        XCTAssertLessThan(scrolling.opacity, full.opacity)
        XCTAssertGreaterThan(scrolling.opacity, 0)
        XCTAssertGreaterThanOrEqual(scrolling.frame.minY, 106)
        XCTAssertNil(placement(scroll: 62))
    }

    func testConstrainedAndNonfiniteDimensionsUseNativeLayout() {
        XCTAssertTrue(KyoProfileCardLayout.supportsGeometry(width: 320, height: 568, safeInset: 0))
        XCTAssertTrue(KyoProfileCardLayout.supportsGeometry(width: 320, height: 568, safeInset: 16))
        XCTAssertFalse(KyoProfileCardLayout.supportsGeometry(width: 320, height: 568, safeInset: 30))
        XCTAssertFalse(KyoProfileCardLayout.supportsGeometry(width: 812, height: 375, safeInset: 44))
        XCTAssertFalse(KyoProfileCardLayout.supportsGeometry(width: 390, height: 460, safeInset: 0))
        XCTAssertFalse(KyoProfileCardLayout.supportsGeometry(width: .infinity, height: 800, safeInset: 0))
        XCTAssertNil(placement(width: .infinity))
        XCTAssertNil(placement(available: 177))
    }

    func testDynamicIslandKeepsAllNativeAvatarCollapseInputs() throws {
        let native = KyoProfileCardLayout.spacing(cardEnabled: false, hasDynamicIsland: true)
        let island = KyoProfileCardLayout.spacing(cardEnabled: true, hasDynamicIsland: true)
        XCTAssertEqual(island, native)
        XCTAssertEqual(island.avatarTop, 0)
        XCTAssertEqual(island.title, 0)
        XCTAssertEqual(island.headerGrowth, 0)
        let expandedSpacing = KyoProfileCardLayout.spacing(cardEnabled: true, hasDynamicIsland: false)
        XCTAssertGreaterThan(expandedSpacing.avatarTop, 0)
        XCTAssertGreaterThan(expandedSpacing.title, 0)
        XCTAssertEqual(expandedSpacing.headerGrowth, expandedSpacing.avatarTop + expandedSpacing.title)
        let initialScroll: CGFloat = 5
        let photo = CGRect(x: 145, y: 59 + 22 + island.avatarTop - initialScroll, width: 100, height: 100)
        let card = try XCTUnwrap(KyoProfileCardLayout.placement(width: 390, safeInset: 16, navigationBottom: 103, contentOffset: initialScroll, avatar: photo, detailsBottom: 221, availableBottom: 245))
        XCTAssertEqual(card.frame.minY, photo.midY)
        XCTAssertEqual(card.opacity, 1)
        XCTAssertLessThanOrEqual(card.frame.maxY, 241)
    }

    func testMatchesSectionMarginAndCannotCoverActionsOnSmallPhones() throws {
        for width: CGFloat in [320, 375, 393, 430] {
            let frame = try XCTUnwrap(placement(width: width, safeInset: 16)).frame
            XCTAssertEqual(frame.minX, 16)
            XCTAssertEqual(width - frame.maxX, 16)
            XCTAssertLessThanOrEqual(frame.maxY, 280)
        }
        XCTAssertEqual(try XCTUnwrap(placement(scroll: 5)).opacity, 1)
        XCTAssertNil(placement(available: 196), "No room for an identity card above the actions.")
    }

    func testV2ProfileCardAlignsWithNativeRowsOnAsymmetricSafeAreas() throws {
        let viewport: CGFloat = 390
        for (left, right) in [(CGFloat(44), CGFloat(0)), (0, 44), (20, 32), (0, 0)] {
            let width = viewport - left - right
            let center = left + width / 2
            let avatar = CGRect(x: center - 60, y: 76, width: 120, height: 120)
            XCTAssertTrue(KyoProfileCardLayout.supportsGeometry(width: width, height: 844, safeInset: 16))
            let card = try XCTUnwrap(KyoProfileCardLayout.placement(width: width, safeInset: 16,
                bandMinX: left, navigationBottom: 103, contentOffset: 0, avatar: avatar,
                detailsBottom: 245, availableBottom: 270))
            XCTAssertEqual(card.frame.minX, left + 16)
            XCTAssertEqual(card.frame.maxX, viewport - right - 16)
            XCTAssertEqual(card.frame.midX, avatar.midX)
        }
    }

    func testV2NativeHeaderBoundsAndCollapseUseTheSameCard() throws {
        // ProfileHeaderLayout's native portrait positions for the 402 × 874 viewport.
        let rest = try XCTUnwrap(KyoProfileCardLayout.placement(width: 402, safeInset: 16,
            navigationBottom: 108, contentOffset: 0, avatar: CGRect(x: 141, y: 76, width: 120, height: 120),
            detailsBottom: 261, availableBottom: 278))
        XCTAssertEqual(rest.frame.minY, 136)
        XCTAssertTrue(rest.frame.contains(CGPoint(x: 201, y: 251)))
        XCTAssertLessThan(rest.frame.maxY, 278)
        XCTAssertEqual(KyoProfileCardLayout.opacity(contentOffset: 0), 1)
        XCTAssertEqual(KyoProfileCardLayout.opacity(contentOffset: 35), 0.5)
        XCTAssertEqual(KyoProfileCardLayout.opacity(contentOffset: 62), 0)
        XCTAssertEqual(KyoProfileCardLayout.opacity(contentOffset: .nan), 0)
    }

    func testOffByDefaultAndSeparateFromExistingAvatarEffects() throws {
        let name = "KyoProfileCardLayoutTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = KyoProfilePreferences(defaults: defaults)
        XCTAssertFalse(preferences.decoration(.cardLayout, accountRecordId: 1))
        preferences.setDecoration(.floatingBubbles, enabled: true, accountRecordId: 1)
        preferences.setDecoration(.cardLayout, enabled: true, accountRecordId: 1)
        XCTAssertTrue(preferences.decoration(.floatingBubbles, accountRecordId: 1))
        XCTAssertTrue(preferences.decoration(.cardLayout, accountRecordId: 1))
        XCTAssertFalse(preferences.decoration(.cardLayout, accountRecordId: 2))
        preferences.setDecoration(.cardLayout, enabled: false, accountRecordId: 1)
        XCTAssertTrue(preferences.decoration(.floatingBubbles, accountRecordId: 1))
    }

    func testRegistrationRowOnlyUsesMonthProvidedForAnEligiblePerson() throws {
        let suite = "KyoRegistrationTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = KyoProfilePreferences(defaults: defaults)
        func display(_ value: String?, own: Bool = false, bot: Bool = false, deleted: Bool = false, secret: Bool = false) -> KyoProfilePreferences.RegistrationDisplay? {
            return preferences.registrationDisplay(serverValue: value, isOwnProfile: own, isBot: bot, isDeleted: deleted, isSecretChat: secret)
        }

        XCTAssertNil(display("12.2022"))
        preferences[.registrationDate] = true
        XCTAssertEqual(display("12.2022"), .month(monthIndex: 11, yearSince1900: 122))
        XCTAssertEqual(display(nil), .unavailable)
        XCTAssertEqual(display("13.2022"), .unavailable)
        XCTAssertNil(display("12.2022", own: true))
        XCTAssertNil(display("12.2022", bot: true))
        XCTAssertNil(display("12.2022", deleted: true))
        XCTAssertNil(display("12.2022", secret: true))
    }
}
