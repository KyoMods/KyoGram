import AstroSettings
#if canImport(UIKit)
import UIKit
#endif
import Foundation
import XCTest

/// Exercises the UIKit surface used by both profile implementations, not a reference drawing.
final class KyoProfileVisualTests: XCTestCase {
    #if canImport(UIKit)
    @MainActor
    func testBubbleTintFollowsTheVisibleCoverNotTheCurrentAccent() {
        let accent = UIColor(red: 0.1, green: 0.15, blue: 0.22, alpha: 1)
        XCTAssertEqual(AstroProfilePreferences.bubbleTint(accent: accent, cover: nil), accent)
        XCTAssertEqual(AstroProfilePreferences.bubbleTint(accent: accent, cover: accent), .white)
        XCTAssertEqual(AstroProfilePreferences.bubbleTint(accent: .white, cover: .white), .black)
        XCTAssertEqual(AstroProfilePreferences.bubbleTint(accent: .yellow, cover: .yellow), .black)
    }

    @MainActor
    func testNativeCardResizesWithoutHidingOrInterceptingHeaderControls() throws {
        let surface = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 300))
        let button = UIButton(frame: CGRect(x: 145, y: 94, width: 100, height: 100))
        surface.addSubview(button)
        let card = AstroProfileIdentityCardView(frame: .zero)
        surface.insertSubview(card, at: 0)

        for width: CGFloat in [390, 320, 430] {
            let frame = try XCTUnwrap(AstroProfileCardLayout.placement(width: width, safeInset: 16,
                navigationBottom: 82, contentOffset: 0, avatar: button.frame,
                detailsBottom: 224, availableBottom: 246)).frame
            card.frame = frame
            card.update(surface: .black, accent: .cyan, ink: .white, isDark: true, hasCoverColor: false)
            card.setNeedsLayout()
            card.layoutIfNeeded()
            let effect = try XCTUnwrap(card.subviews.compactMap { $0 as? UIVisualEffectView }.first)
            effect.layoutIfNeeded()
            XCTAssertEqual(effect.frame, card.bounds)
            XCTAssertGreaterThan(card.layer.cornerRadius, 0)
            XCTAssertGreaterThan(card.layer.borderWidth, 0)
            XCTAssertTrue(card.clipsToBounds)
            XCTAssertTrue(card.accessibilityElementsHidden)
            XCTAssertNil(card.hitTest(CGPoint(x: 1, y: 1), with: nil))
            XCTAssertTrue(surface.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY), with: nil) === button)
        }
    }

    @MainActor
    func testReusedCardSwitchesBetweenPlainAndColoredCoversWithoutStackingEffects() throws {
        let card = AstroProfileIdentityCardView(frame: CGRect(x: 0, y: 0, width: 352, height: 121))
        func paint(_ cover: Bool) {
            card.update(surface: .yellow, accent: .red, ink: .black, isDark: false, hasCoverColor: cover)
            card.layoutIfNeeded()
        }
        paint(false)
        let effect = try XCTUnwrap(card.subviews.compactMap { $0 as? UIVisualEffectView }.first)
        let gradient = try XCTUnwrap(effect.contentView.layer.sublayers?.compactMap { $0 as? CAGradientLayer }.first)
        let initialBorder = try XCTUnwrap(card.layer.borderColor)
        XCTAssertEqual(gradient.colors?.count, 2)
        paint(true)
        XCTAssertNotEqual(initialBorder, card.layer.borderColor)
        paint(false)
        XCTAssertEqual(initialBorder, card.layer.borderColor)
        XCTAssertEqual(card.subviews.compactMap { $0 as? UIVisualEffectView }.count, 1)
        XCTAssertEqual(effect.contentView.layer.sublayers?.compactMap { $0 as? CAGradientLayer }.count, 1)
        if UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled {
            XCTAssertNil(effect.effect)
            XCTAssertEqual(card.backgroundColor, .yellow)
        } else {
            XCTAssertNotNil(effect.effect)
            let colors = try XCTUnwrap(gradient.colors as? [CGColor])
            XCTAssertTrue(colors.allSatisfy { $0.alpha > 0 })
        }
    }

    @MainActor
    func testGiftPreviewObserverUsesFreshOptInInTheSamePreview() {
        let accountRecordId = Int64.random(in: 1 ... Int64.max)
        let key = "AstroGram.profileDecoration.\(accountRecordId).giftGlass"
        let defaults = UserDefaults.standard
        defer { defaults.removeObject(forKey: key) }
        let preferences = AstroProfilePreferences()
        let icon = CGRect(x: 10, y: 1, width: 18, height: 18)
        let expected = icon.insetBy(dx: -1.5, dy: -1.5)
        var actual: [[CGRect]] = []
        let observer = AstroProfileDecorationAccessibilityObserver {
            actual.append(preferences.giftPreviewGlassFrames(accountRecordId: accountRecordId, decodedIconFrames: [icon], reduceTransparency: false, increaseContrast: false))
        }
        withExtendedLifetime(observer) {
            preferences.setDecoration(.giftGlass, enabled: true, accountRecordId: accountRecordId)
            preferences.setDecoration(.giftGlass, enabled: false, accountRecordId: accountRecordId)
        }
        XCTAssertEqual(actual, [[expected], []])
    }

    #endif

    func testPastedAliasHasIdenticalSingleLineTextOnBothOwnProfileSurfaces() throws {
        let suite = "KyoAliasTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroProfilePreferences(defaults: defaults)
        let key = "AstroGram.profile.localAlias.9"
        let emoji = "👩🏽‍💻"
        // This is also the read path for aliases saved by earlier releases.
        defaults.set("Ada\tLovelace\r\n\t" + emoji + "\u{7}", forKey: key)
        let expected = "Ada Lovelace " + emoji
        XCTAssertEqual(preferences.alias(accountId: 9), expected)
        XCTAssertEqual(preferences.ownHeaderAlias(accountId: 9, viewedPeerId: 9, isOwnProfileSurface: true), expected)
        preferences.setAlias("\u{0}\u{7}\t", accountId: 9)
        XCTAssertNil(preferences.alias(accountId: 9))
        XCTAssertNil(defaults.object(forKey: key))
    }

    func testAliasLengthLimitDoesNotPersistTrailingAlignmentSpace() throws {
        let suite = "KyoAliasTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = AstroProfilePreferences(defaults: defaults)
        let prefix = String(repeating: "я", count: 47)
        preferences.setAlias(prefix + " remainder", accountId: 9)
        XCTAssertEqual(defaults.string(forKey: "AstroGram.profile.localAlias.9"), prefix)
        XCTAssertEqual(preferences.alias(accountId: 9), prefix)
    }

    func testContactAndCreationSwitchesDriveTheSameFactsOnBothProfileScreens() throws {
        let suite = "KyoProfileFactsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = AstroProfilePreferences(defaults: defaults)
        func person(_ mutual: Bool, own: Bool = false, bot: Bool = false, deleted: Bool = false, secret: Bool = false) -> AstroProfilePreferences.Fact? {
            prefs.fact(from: .person(isSelf: own, isBot: bot, isDeleted: deleted, mutual: mutual), isSecretChat: secret)
        }
        let group: AstroProfilePreferences.FactSource = .group(created: 100)
        XCTAssertNil(person(true))
        XCTAssertNil(prefs.fact(from: group, isSecretChat: false))
        prefs[.mutualContact] = true
        XCTAssertEqual(person(true), .mutual(true))
        XCTAssertEqual(person(false), .mutual(false))
        XCTAssertNil(person(true, own: true))
        XCTAssertNil(person(true, bot: true))
        XCTAssertNil(person(true, deleted: true))
        XCTAssertNil(person(true, secret: true))
        XCTAssertNil(prefs.fact(from: group, isSecretChat: false))
        prefs[.creationDate] = true
        XCTAssertEqual(prefs.fact(from: group, isSecretChat: false), .created(100))
        XCTAssertNil(prefs.fact(from: group, isSecretChat: true))
        XCTAssertNil(prefs.fact(from: .group(created: 0), isSecretChat: false))
        XCTAssertEqual(prefs.fact(from: .channel(date: 100, hasLeft: true), isSecretChat: false), .created(100))
        XCTAssertNil(prefs.fact(from: .channel(date: 100, hasLeft: false), isSecretChat: false),
                     "A subscriber's joined date is not a channel creation date.")
    }

    func testProfileSettingsSwitchNotifiesVisibleScreensOnlyOnEffectiveChange() {
        let defaults = UserDefaults.standard
        let key = "AstroGram.profile.mutualContact"
        let old = defaults.object(forKey: key)
        defer {
            if let old { defaults.set(old, forKey: key) } else { defaults.removeObject(forKey: key) }
        }
        defaults.set(false, forKey: key)
        let changed = expectation(description: "one refresh per effective switch change")
        changed.expectedFulfillmentCount = 2
        changed.assertForOverFulfill = true
        let token = NotificationCenter.default.addObserver(forName: AstroProfilePreferences.metadataDidChange, object: nil, queue: nil) { _ in
            changed.fulfill()
        }
        defer { NotificationCenter.default.removeObserver(token) }
        let preferences = AstroProfilePreferences()
        preferences[.mutualContact] = true
        preferences[.mutualContact] = true
        preferences[.mutualContact] = false
        wait(for: [changed], timeout: 1)
    }
}
