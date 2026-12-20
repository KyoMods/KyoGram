import XCTest
@testable import ChatTextInputPanelNode

final class KyoComposerControlsTests: XCTestCase {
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
