import XCTest
@testable import ChatTextInputPanelNode

final class KyoComposerControlsTests: XCTestCase {
    func testDetailedPresetHullPreservesClearGlassAndStaysTranslucent() throws {
        for isDark in [false, true] {
            XCTAssertNil(KyoComposerControls.presetHullTintOpacity(prefersClearGlass: true, isDark: isDark))
            let opacity = try XCTUnwrap(KyoComposerControls.presetHullTintOpacity(prefersClearGlass: false, isDark: isDark))
            XCTAssertGreaterThan(opacity, 0)
            XCTAssertLessThan(opacity, 1)
        }
    }

    func testRightAccessoriesDoNotDisappearWhenSuppliedToEitherSlot() {
        let soloMicrophone = KyoComposerControls.rightAccessorySlots(primary: .liveMicrophone, secondary: nil)
        XCTAssertNil(soloMicrophone.primary)
        XCTAssertEqual(soloMicrophone.secondary, 0)
        let reversedPair = KyoComposerControls.rightAccessorySlots(primary: .liveMicrophone, secondary: .stars)
        XCTAssertEqual(reversedPair.primary, 1)
        XCTAssertEqual(reversedPair.secondary, 0)
        let emptyAndMicrophone = KyoComposerControls.rightAccessorySlots(primary: .empty, secondary: .liveMicrophone)
        XCTAssertEqual(emptyAndMicrophone.primary, 0)
        XCTAssertEqual(emptyAndMicrophone.secondary, 1)
        let emptySecondary = KyoComposerControls.rightAccessorySlots(primary: nil, secondary: .empty)
        XCTAssertNil(emptySecondary.primary)
        XCTAssertEqual(emptySecondary.secondary, 1)
        let microphoneAndEmpty = KyoComposerControls.rightAccessorySlots(primary: .liveMicrophone, secondary: .empty)
        XCTAssertEqual(microphoneAndEmpty.secondary, 0)
    }

    func testTrailingInsetCountsOnlyVisibleAccessories() {
        XCTAssertNil(KyoComposerControls.auxiliaryTrailingInset(liveMicrophoneWidth: nil, starsWidth: nil))
        XCTAssertEqual(KyoComposerControls.auxiliaryTrailingInset(liveMicrophoneWidth: 40, starsWidth: nil), 54)
        XCTAssertEqual(KyoComposerControls.auxiliaryTrailingInset(liveMicrophoneWidth: nil, starsWidth: 35), 49)
        XCTAssertEqual(KyoComposerControls.auxiliaryTrailingInset(liveMicrophoneWidth: 40, starsWidth: 35), 95)
    }

    func testReclaimOnlyWhenRecorderIsTheSoleHiddenControl() {
        for mask in 0 ..< 32 {
            let reclaimed = KyoComposerControls.reclaimsRecorderSlot(
                hideRecorder: mask & 1 != 0, recording: mask & 2 != 0,
                mediaKeyboard: mask & 4 != 0, stopStreaming: mask & 8 != 0, anotherAction: mask & 16 != 0
            )
            XCTAssertEqual(reclaimed, mask == 1, "control mask: \(mask)")
        }
    }

    func testHiddenMicGivesItsWidthBackToTheFieldWithoutConsumingSafeInsets() {
        XCTAssertEqual(KyoComposerControls.fieldTrailingInset(ordinaryMargin: 8.0, reclaimRecorderSlot: false), 54.0)
        XCTAssertEqual(KyoComposerControls.fieldTrailingInset(ordinaryMargin: 8.0, reclaimRecorderSlot: true), 8.0)
        XCTAssertEqual(KyoComposerControls.fieldTrailingInset(ordinaryMargin: 14.0, reclaimRecorderSlot: true), 14.0)
    }

    func testSenderSelectionIsConservative() {
        for selected: Bool? in [true, false, nil] {
            for fallback in [true, false] {
                for available in [true, false] {
                    for preserve in [true, false] {
                        let hidden = KyoComposerControls.hidesPersonalSender(accountIsAvailable: available, selectedIsAccount: selected, defaultLooksPersonal: fallback, preserveRoleChoice: preserve)
                        if !available || preserve || selected == false {
                            XCTAssertFalse(hidden)
                        } else {
                            XCTAssertEqual(hidden, selected == true || fallback)
                        }
                    }
                }
            }
        }
    }
}
