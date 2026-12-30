/* Run from the repository root with:
 * cc -std=c11 -Wall -Wextra -Werror KyoGram/Tests/KyoChatCameraFormatTest.c -o /tmp/KyoChatCameraFormatTest
 */
#include <assert.h>
#include "../../submodules/LegacyComponents/Sources/KyoChatCameraFormat.h"

int main(void) {
    assert(KyoChatCameraMatchesFormat(1280, 720, 30, 1280, 720, true, 24.0, 60.0));
    assert(KyoChatCameraMatchesFormat(1920, 1080, 60, 1920, 1080, true, 30.0, 60.0));
    assert(!KyoChatCameraMatchesFormat(1920, 1080, 60, 1920, 1080, true, 30.0, 59.94));
    assert(!KyoChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, true, 60.0, 120.0));
    assert(!KyoChatCameraMatchesFormat(1280, 720, 30, 1920, 1080, true, 24.0, 60.0));
    assert(!KyoChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, false, 24.0, 60.0));
    assert(!KyoChatCameraMatchesFormat(3840, 2160, 30, 3840, 2160, true, 24.0, 60.0));
    assert(!KyoChatCameraMatchesFormat(1920, 1080, 25, 1920, 1080, true, 24.0, 60.0));
    assert(!KyoChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, true, NAN, 60.0));
    assert(!KyoChatCameraMatchesFormat(1920, 1080, 30, 1920, 1080, true, 24.0, INFINITY));
    // Auto/unsupported preferences do not take control; writer creation,
    // active recording, and finalization all block device/lease changes.
    assert(KyoChatCameraChooseLeaseAction(false, false, false, false) == KyoChatCameraLeaseLeaveUnchanged);
    assert(KyoChatCameraChooseLeaseAction(false, true, false, false) == KyoChatCameraLeaseLeaveUnchanged);
    assert(KyoChatCameraChooseLeaseAction(false, true, true, false) == KyoChatCameraLeaseApplyProfile);
    assert(KyoChatCameraChooseLeaseAction(true, true, true, true) == KyoChatCameraLeaseLeaveUnchanged);
    assert(KyoChatCameraChooseLeaseAction(true, false, false, true) == KyoChatCameraLeaseLeaveUnchanged);
    assert(KyoChatCameraChooseLeaseAction(false, false, false, true) == KyoChatCameraLeaseRestoreStock);
    assert(KyoChatCameraChooseLeaseAction(false, true, false, true) == KyoChatCameraLeaseRestoreStock);
    // A warm-up timer cannot start after release, owner change, pause or input replacement.
    assert(KyoChatCameraCanBeginStagedClip(true, true, true, true));
    assert(!KyoChatCameraCanBeginStagedClip(false, true, true, true));
    assert(!KyoChatCameraCanBeginStagedClip(true, false, true, true));
    assert(!KyoChatCameraCanBeginStagedClip(true, true, false, true));
    assert(!KyoChatCameraCanBeginStagedClip(true, true, true, false));
    assert(KyoChatCameraAcceptClip(true, false, true));
    assert(!KyoChatCameraAcceptClip(false, false, true));   /* old owner */
    assert(!KyoChatCameraAcceptClip(true, true, true));     /* stop/cancel */
    assert(!KyoChatCameraAcceptClip(true, false, false));   /* terminal failure */
    return 0;
}
