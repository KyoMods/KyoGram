import XCTest
@testable import ChatTextInputPanelNode

final class KyoComposerControlsTests: XCTestCase {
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

    func testRemovingCustomActionsRestoresTheRecorderAndEmptySlotsDoNotReserveWidth() {
        typealias Kind = KyoComposerControls.RightAccessoryKind
        // Successive updates of one composer, including a live mic supplied in the secondary slot.
        let updates: [(Kind?, Kind?, Bool, Bool)] = [
            (.stars, nil, true, true), (nil, .liveMicrophone, false, true),
            (.empty, .empty, true, false), (nil, .empty, false, false), (nil, nil, false, false)
        ]
        for (primary, secondary, expectedHidden, expectedWidth) in updates {
            let state = KyoComposerControls.accessoryLayout(primary: primary, secondary: secondary)
            XCTAssertEqual(state.hideNativeCluster, expectedHidden)
            XCTAssertEqual(state.reservesWidth, expectedWidth)
            let reclaim = KyoComposerControls.reclaimsRecorderSlot(hideRecorder: true, recording: false, mediaKeyboard: false, stopStreaming: false, anotherAction: state.reservesWidth)
            XCTAssertEqual(KyoComposerControls.fieldTrailingInset(ordinaryMargin: 8, reclaimRecorderSlot: reclaim), expectedWidth ? 54 : 8)
        }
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
