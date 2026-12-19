/* Run from the repository root with:
 * cc -std=c11 -Wall -Wextra -Werror AstroGram/Tests/AstroChatCameraFormatTest.c -o /tmp/AstroChatCameraFormatTest
 */
#include <assert.h>
#include "../../submodules/LegacyComponents/Sources/AstroChatCameraFormat.h"

int main(void) {
    assert(AstroChatCameraMatchesFormat(1280, 720, 30, 1280, 720, true, 24.0, 60.0));
    assert(AstroChatCameraMatchesFormat(1920, 1080, 60, 1920, 1080, true, 30.0, 60.0));
    assert(!AstroChatCameraMatchesFormat(1920, 1080, 60, 1920, 1080, true, 30.0, 59.94));
    assert(!AstroChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, true, 60.0, 120.0));
    assert(!AstroChatCameraMatchesFormat(1280, 720, 30, 1920, 1080, true, 24.0, 60.0));
    assert(!AstroChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, false, 24.0, 60.0));
    assert(!AstroChatCameraMatchesFormat(3840, 2160, 30, 3840, 2160, true, 24.0, 60.0));
    assert(!AstroChatCameraMatchesFormat(1920, 1080, 25, 1920, 1080, true, 24.0, 60.0));
    assert(!AstroChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, true, NAN, 60.0));
    assert(!AstroChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, true, 24.0, INFINITY));
    // Auto/unsupported preferences do not take control; writer creation,
    // active recording, and finalization all block device/lease changes.
    assert(AstroChatCameraChooseLeaseAction(false, false, false, false) == AstroChatCameraLeaseLeaveUnchanged);
    assert(AstroChatCameraChooseLeaseAction(false, true, false, false) == AstroChatCameraLeaseLeaveUnchanged);
    assert(AstroChatCameraChooseLeaseAction(false, true, true, false) == AstroChatCameraLeaseApplyProfile);
    assert(AstroChatCameraChooseLeaseAction(true, true, true, true) == AstroChatCameraLeaseLeaveUnchanged);
    assert(AstroChatCameraChooseLeaseAction(true, false, false, true) == AstroChatCameraLeaseLeaveUnchanged);
    assert(AstroChatCameraChooseLeaseAction(false, false, false, true) == AstroChatCameraLeaseRestoreStock);
    assert(AstroChatCameraChooseLeaseAction(false, true, false, true) == AstroChatCameraLeaseRestoreStock);
    // A warm-up timer cannot start after release, owner change, pause or input replacement.
    assert(AstroChatCameraCanBeginStagedClip(true, true, true, true));
    assert(!AstroChatCameraCanBeginStagedClip(false, true, true, true));
    assert(!AstroChatCameraCanBeginStagedClip(true, false, true, true));
    assert(!AstroChatCameraCanBeginStagedClip(true, true, false, true));
    assert(!AstroChatCameraCanBeginStagedClip(true, true, true, false));
    assert(AstroChatCameraAcceptClip(true, false, true));
    assert(!AstroChatCameraAcceptClip(false, false, true));   /* old owner */
    assert(!AstroChatCameraAcceptClip(true, true, true));     /* stop/cancel */
    assert(!AstroChatCameraAcceptClip(true, false, false));   /* terminal failure */
    return 0;
}
