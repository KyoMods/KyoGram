#ifndef ASTRO_CHAT_CAMERA_FORMAT_H
#define ASTRO_CHAT_CAMERA_FORMAT_H

#include <stdbool.h>
#include <stdint.h>
#include <math.h>

// Keep the supported profiles within the ordinary chat camera writer's stock
// 1080p envelope. Never select a still, high-frame-rate-only, or upscaled format.
static inline bool AstroChatCameraMatchesFormat(
    int32_t requestedWidth, int32_t requestedHeight, int32_t requestedFPS,
    int32_t actualWidth, int32_t actualHeight, bool isVideoRange,
    double minimumFPS, double maximumFPS
) {
    const bool knownSize = (requestedWidth == 1280 && requestedHeight == 720)
        || (requestedWidth == 1920 && requestedHeight == 1080);
    return knownSize && (requestedFPS == 30 || requestedFPS == 60)
        && actualWidth == requestedWidth && actualHeight == requestedHeight
        && isVideoRange && isfinite(minimumFPS) && isfinite(maximumFPS)
        && minimumFPS > 0.0 && maximumFPS <= 60.0
        && minimumFPS <= requestedFPS && maximumFPS >= requestedFPS;
}

typedef enum {
    AstroChatCameraLeaseLeaveUnchanged,
    AstroChatCameraLeaseApplyProfile,
    AstroChatCameraLeaseRestoreStock
} AstroChatCameraLeaseAction;

static inline AstroChatCameraLeaseAction AstroChatCameraChooseLeaseAction(
    bool clipInFlight, bool hasCurrentOwner, bool hasSupportedProfile, bool previouslyApplied
) {
    if (clipInFlight)
        return AstroChatCameraLeaseLeaveUnchanged;
    if (hasCurrentOwner && hasSupportedProfile)
        return AstroChatCameraLeaseApplyProfile;
    return previouslyApplied ? AstroChatCameraLeaseRestoreStock : AstroChatCameraLeaseLeaveUnchanged;
}

static inline bool AstroChatCameraCanBeginStagedClip(
    bool sameGeneration, bool sameOwner, bool running, bool inputStillInstalled
) {
    return sameGeneration && sameOwner && running && inputStillInstalled;
}

static inline bool AstroChatCameraAcceptClip(bool sameOwner, bool wasCancelled, bool writerSucceeded) {
    return sameOwner && !wasCancelled && writerSucceeded;
}

#endif
