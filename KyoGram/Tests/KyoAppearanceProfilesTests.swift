import KyoSettings
import Foundation
import XCTest

final class KyoAppearanceProfilesTests: XCTestCase {
    private func isolated(_ test: (UserDefaults) throws -> Void) throws {
        let suite = "KyoAppearanceProfilesTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try test(defaults)
    }

    func testSwitchPreservesExistingStandardOptionsAndNativeAppearance() throws {
        try isolated { defaults in
            let standard = KyoAppearanceOptions(preset: .ember, accent: .amber, bubbleShape: .rounded)
            let data = try JSONEncoder().encode(standard)
            defaults.set(data, forKey: "KyoGram.appearance.options.v1")
            defaults.set(Data([0x42]), forKey: "native-settings-sentinel")
            let preferences = KyoAppearancePreferences(defaults: defaults)
            XCTAssertEqual(preferences.selection.profile, .standard)
            XCTAssertEqual(preferences.options, standard)
            for profile in [KyoAppearanceProfile.work, .home, .night] {
                preferences.selectProfile(profile)
                let reopening = KyoAppearancePreferences(defaults: defaults)
                XCTAssertEqual(reopening.selection.profile, profile)
                XCTAssertEqual(reopening.options, profile.defaultOptions)
                XCTAssertEqual(defaults.data(forKey: "KyoGram.appearance.options.v1"), data)
            }
            preferences.selectProfile(.standard)
            XCTAssertEqual(preferences.options, standard)
            XCTAssertEqual(defaults.data(forKey: "native-settings-sentinel"), Data([0x42]))
        }
    }

    func testProfileEditsStayInThatProfile() throws {
        try isolated { defaults in
            let preferences = KyoAppearancePreferences(defaults: defaults)
            preferences.selectProfile(.work)
            let work = KyoAppearanceOptions(preset: .harbor, accent: .teal, bubbleShape: .balanced, senderColors: .neutral)
            preferences.setOptions(work)
            preferences.selectProfile(.home)
            XCTAssertEqual(preferences.options, KyoAppearanceProfile.home.defaultOptions)
            preferences.setOptions(KyoAppearanceOptions()) // Explicit native styling for this profile.
            XCTAssertEqual(preferences.options, KyoAppearanceOptions())
            preferences.selectProfile(.work)
            XCTAssertEqual(preferences.options, work)
            preferences.selectProfile(.home)
            XCTAssertEqual(preferences.options, KyoAppearanceOptions())
            XCTAssertNil(defaults.data(forKey: "KyoGram.appearance.options.v1"))
        }
    }

    func testNightHasRealLightAndDarkPalettesWithoutForcingAnAppearanceMode() throws {
        for profile in [KyoAppearanceProfile.work, .home, .night] {
            let options = profile.defaultOptions
            let day = try XCTUnwrap(options.preset.palette(dark: false))
            let night = try XCTUnwrap(options.preset.palette(dark: true))
            XCTAssertNotEqual(day, night)
            XCTAssertEqual(options.resolved(increaseContrast: true), KyoAppearanceOptions())
        }
        let corners = try XCTUnwrap(KyoAppearanceBubbleShape.balanced.corners(preset: .native))
        XCTAssertEqual(corners.main, 14)
        XCTAssertLessThan(corners.auxiliary, corners.main)
        XCTAssertFalse(corners.merge)
    }

    func testPortablePresetBytesAndProfileStoreDoNotOverlap() throws {
        try isolated { defaults in
            let preferences = KyoAppearancePreferences(defaults: defaults)
            let file = KyoAppearancePreset.capture(accountRecordId: 7, defaults: defaults).encode()
            preferences.selectProfile(.night)
            let next = KyoAppearanceOptions(preset: .harbor, accent: .teal)
            preferences.setOptions(next)
            XCTAssertEqual(KyoAppearancePreset.capture(accountRecordId: 7, defaults: defaults).encode(), file)
            try KyoAppearancePreset.decode(file).apply(accountRecordId: 7, defaults: defaults)
            XCTAssertEqual(preferences.selection.profile, .night)
            XCTAssertEqual(preferences.options, next)
        }
    }

    func testMalformedProfileStateDoesNotEraseOrdinaryOptions() throws {
        try isolated { defaults in
            let choices = KyoAppearanceOptions(preset: .meadow)
            let preferences = KyoAppearancePreferences(defaults: defaults)
            preferences.setOptions(choices)
            defaults.set(Data([0xff, 0x00]), forKey: "KyoGram.appearance.profiles.v1")
            XCTAssertEqual(preferences.selection.profile, .standard)
            XCTAssertEqual(preferences.options, choices)
        }
    }
}
