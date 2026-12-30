#import <LegacyComponents/PGCameraCaptureSession.h>
#import <LegacyComponents/PGCameraMovieWriter.h>
#import "KyoChatCameraFormat.h"
#import "PGRectangleDetector.h"

#import <LegacyComponents/LegacyComponentsGlobals.h>
#import <LegacyComponents/TGPhotoEditorUtils.h>
#import <LegacyComponents/TGMediaVideoConverter.h>

#import "LegacyComponentsInternal.h"

#if !TARGET_OS_MACCATALYST // Catalyst: the macOS SDK has no top-level <endian.h>/<Endian.h>; nothing from it is used here
#import <Endian.h>
#endif

#import <Accelerate/Accelerate.h>

#import <AVFoundation/AVFoundation.h>
#import <SSignalKit/SSignalKit.h>

#import <LegacyComponents/POPSpringAnimation.h>

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

const NSInteger PGCameraFrameRate = 30;

@implementation PGKyoChatVideoProfile
- (instancetype)initWithWidth:(int32_t)width height:(int32_t)height fps:(int32_t)fps
{
    self = [super init];
    if (self != nil) {
        _width = width;
        _height = height;
        _fps = fps;
    }
    return self;
}
@end

static AVCaptureDeviceFormat *KyoChatVideoFormatForDevice(AVCaptureDevice *device, PGKyoChatVideoProfile *profile)
{
    if (device == nil || profile == nil)
        return nil;

    AVCaptureDeviceFormat *candidate = nil;
    const CMTime frameDuration = CMTimeMake(1, MAX(1, profile.fps));
    for (AVCaptureDeviceFormat *format in device.formats) {
        CMFormatDescriptionRef description = format.formatDescription;
        if (description == nil || CMFormatDescriptionGetMediaType(description) != kCMMediaType_Video)
            continue;
        CMVideoDimensions size = CMVideoFormatDescriptionGetDimensions(description);
        bool isVideoRange = CMFormatDescriptionGetMediaSubType(description) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange;
        for (AVFrameRateRange *range in format.videoSupportedFrameRateRanges) {
            if (!KyoChatCameraMatchesFormat(profile.width, profile.height, profile.fps, size.width, size.height,
                                             isVideoRange, range.minFrameRate, range.maxFrameRate)
                || !CMTIME_IS_NUMERIC(range.minFrameDuration) || !CMTIME_IS_NUMERIC(range.maxFrameDuration)
                || CMTimeCompare(frameDuration, range.minFrameDuration) < 0
                || CMTimeCompare(frameDuration, range.maxFrameDuration) > 0)
                continue;

            if (format == device.activeFormat)
                return format;
            if (candidate == nil)
                candidate = format;
            break;
        }
    }
    return candidate;
}

@interface PGCameraCaptureSession () <AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate, AVCaptureMetadataOutputObjectsDelegate>
{
    PGCameraMode _currentMode;
    
    PGCameraPosition _preferredCameraPosition;
    
    PGCameraFlashMode _photoFlashMode;
    PGCameraFlashMode _videoFlashMode;
    
    AVCaptureDeviceInput *_videoInput;
    AVCaptureDeviceInput *_audioInput;
        
    AVCaptureDevice *_audioDevice;
    
    dispatch_queue_t _videoQueue;
    dispatch_queue_t _audioQueue;
    dispatch_queue_t _metadataQueue;
    SQueue *_audioSessionQueue;
    
    bool _captureNextFrame;
    bool _capturingForVideoThumbnail;
    
    NSInteger _frameRate;
    NSUUID *_kyoChatVideoOwner;
    PGKyoChatVideoProfile *_kyoFrontChatProfile;
    PGKyoChatVideoProfile *_kyoRearChatProfile;
    PGKyoChatVideoProfile *_kyoAppliedChatProfile;
    NSInteger _kyoDefaultFrameRate;
    NSUUID *_kyoChatClipToken;
    bool _kyoResetAfterChatClip;
    bool _kyoChatClipCancelled;
    void (^_kyoCancelStagedChatClip)(void);
    bool _kyoRestoreOnNextChatClip;

    
    bool _initialized;
    
    AVCaptureVideoOrientation _captureVideoOrientation;
    bool _captureMirrored;
    
    SMetaDisposable *_currentAudioSession;
    bool _hasAudioSession;
}

- (bool)_kyoApplyChatVideoProfileToDevice:(AVCaptureDevice *)device defaultFrameRate:(NSInteger)stockRate;
- (void)_kyoRestoreChatVideoDefaultIfNeeded;
- (PGKyoChatVideoProfile *)_kyoChatProfileForDevice:(AVCaptureDevice *)device;
@property (atomic, readwrite) PGKyoChatVideoClipState kyoChatVideoClipState;
- (void)_kyoStartVideoWriterWithOrientation:(AVCaptureVideoOrientation)orientation mirrored:(bool)mirrored completion:(void (^)(NSURL *, CGAffineTransform, CGSize, NSTimeInterval, bool))completion;
- (void)_kyoFinishChatVideoConfigurationRestoringStock:(bool)restoreStock;
- (void)_kyoCancelStagedChatVideoRestoringStock:(bool)restoreStock;

@property (nonatomic, copy) void(^capturedFrameCompletion)(UIImage *image);

@end

@implementation PGCameraCaptureSession

- (instancetype)initWithMode:(PGCameraMode)mode position:(PGCameraPosition)position
{
    self = [super init];
    if (self != nil)
    {
        _currentMode = mode;
        _photoFlashMode = PGCameraFlashModeOff;
        _videoFlashMode = PGCameraFlashModeOff;
        
        _videoQueue = dispatch_queue_create(NULL, DISPATCH_QUEUE_SERIAL);
        _audioQueue = dispatch_queue_create(NULL, DISPATCH_QUEUE_SERIAL);
        _metadataQueue = dispatch_queue_create(NULL, DISPATCH_QUEUE_SERIAL);
        _audioSessionQueue = [[SQueue alloc] init];
        
        _preferredCameraPosition = position;
        
        _currentAudioSession = [[SMetaDisposable alloc] init];
        
        self.automaticallyConfiguresApplicationAudioSession = false;
        self.usesApplicationAudioSession = true;

    }
    return self;
}

- (void)dealloc
{
    [self endAudioSession];
    [_videoOutput setSampleBufferDelegate:nil queue:NULL];
    [_audioOutput setSampleBufferDelegate:nil queue:NULL];
    [_metadataOutput setMetadataObjectsDelegate:nil queue:NULL];
}

- (void)performInitialConfigurationWithCompletion:(void (^)(void))completion
{
    _initialized = true;
    
    AVCaptureDevice *targetDevice = [PGCameraCaptureSession _deviceWithCameraPosition:_preferredCameraPosition];
    if (targetDevice == nil)
        targetDevice = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    _videoDevice = targetDevice;
        
    NSError *error = nil;
    if (_videoDevice != nil)
    {
        _preferredCameraPosition = [PGCameraCaptureSession _cameraPositionForDevicePosition:_videoDevice.position];
        
        _videoInput = [AVCaptureDeviceInput deviceInputWithDevice:_videoDevice error:&error];
        if (_videoInput != nil && [self canAddInput:_videoInput])
            [self addInput:_videoInput];
        else
            TGLegacyLog(@"ERROR: camera can't add video input");
    }
    else
    {
        _videoInput = nil;
        TGLegacyLog(@"ERROR: camera can't create video device");
    }
    
    if (_currentMode == PGCameraModePhoto || _currentMode == PGCameraModeSquarePhoto)
    {
#if !TARGET_IPHONE_SIMULATOR
        self.sessionPreset = AVCaptureSessionPresetPhoto;
#endif
    }
    else
    {
        bool applied = false;
        if (_kyoChatVideoOwner != nil && _currentMode == PGCameraModeVideo) {
            [self beginConfiguration];
            applied = [self _kyoApplyChatVideoProfileToDevice:_videoDevice defaultFrameRate:PGCameraFrameRate];
            [self commitConfiguration];
        }
        if (!applied)
            [self switchToBestVideoFormatForDevice:_videoDevice];
        [self _addAudioInputRequestAudioSession:true];
        if (!applied)
            [self setFrameRate:PGCameraFrameRate forDevice:_videoDevice];
    }
    
    AVCapturePhotoOutput *imageOutput = [[AVCapturePhotoOutput alloc] init];
    if (@available(iOS 13.0, *)) {
        [imageOutput setMaxPhotoQualityPrioritization:AVCapturePhotoQualityPrioritizationBalanced];
    }
    if ([self canAddOutput:imageOutput])
    {
#if !TARGET_IPHONE_SIMULATOR
        [self addOutput:imageOutput];
#endif
        _imageOutput = imageOutput;
    }
    else
    {
        _imageOutput = nil;
        TGLegacyLog(@"ERROR: camera can't add still image output");
    }
    
    [self resetZoom];
    
    AVCaptureVideoDataOutput *videoOutput = [[AVCaptureVideoDataOutput alloc] init];
    videoOutput.alwaysDiscardsLateVideoFrames = true;
    videoOutput.videoSettings = @{ (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) };
    if ([self canAddOutput:videoOutput])
    {
        [videoOutput setSampleBufferDelegate:self queue:_videoQueue];
#if !TARGET_IPHONE_SIMULATOR
        [self addOutput:videoOutput];
#endif
        _videoOutput = videoOutput;
    }
    else
    {
        _videoOutput = nil;
        TGLegacyLog(@"ERROR: camera can't add video output");
    }
    
    AVCaptureMetadataOutput *metadataOutput = [[AVCaptureMetadataOutput alloc] init];
    if (_videoDevice.position == AVCaptureDevicePositionBack && [self canAddOutput:metadataOutput])
    {
#if !TARGET_IPHONE_SIMULATOR
        [self addOutput:metadataOutput];
#endif
        _metadataOutput = metadataOutput;

        if ([metadataOutput.availableMetadataObjectTypes containsObject:AVMetadataObjectTypeQRCode]) {
            [metadataOutput setMetadataObjectsDelegate:self queue:_metadataQueue];
            metadataOutput.metadataObjectTypes = @[AVMetadataObjectTypeQRCode];
        }
    }
    else
    {
        _metadataOutput = nil;
        TGLegacyLog(@"ERROR: camera can't add metadata output");
    }
    
    self.currentFlashMode = PGCameraFlashModeOff;
    
    [self _enableLowLightBoost];
    [self _enableVideoStabilization];
    
    if (completion != nil)
        completion();
}

- (bool)isResetNeeded
{
    if (self.currentCameraPosition != _preferredCameraPosition)
        return true;
    
    if (self.currentMode == PGCameraModeVideo || self.currentMode == PGCameraModeSquareVideo || self.currentMode == PGCameraModeSquareSwing)
        return true;
    
    if (self.zoomLevel > FLT_EPSILON)
        return true;
    
    return false;
}

- (void)reset
{
    NSAssert([[PGCameraCaptureSession cameraQueue] isCurrentQueue], @"[[PGCameraCaptureSession cameraQueue] isCurrentQueue]");
    if (_kyoChatClipToken != nil) {
        _kyoResetAfterChatClip = true;
        return;
    }
    [self beginConfiguration];
    
    [self _removeAudioInputEndAudioSession:true];
    
    if (self.currentCameraPosition != _preferredCameraPosition)
    {
        [self removeInput:_videoInput];

        AVCaptureDevice *targetDevice = [PGCameraCaptureSession _deviceWithCameraPosition:_preferredCameraPosition];
        if (targetDevice == nil)
            targetDevice = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
        
        _videoDevice = targetDevice;
        if (_videoDevice != nil)
        {
            _videoInput = [AVCaptureDeviceInput deviceInputWithDevice:_videoDevice error:nil];
            if (_videoInput != nil)
                [self addInput:_videoInput];
        }
    }
    
    _kyoAppliedChatProfile = nil;
    _kyoRestoreOnNextChatClip = false;
    [self resetFlashMode];
    
    if (self.currentMode != PGCameraModePhoto)
    {
        if (self.currentMode == PGCameraModeVideo || self.currentMode == PGCameraModeSquareVideo)
            self.sessionPreset = AVCaptureSessionPresetPhoto;
        
        _currentMode = PGCameraModePhoto;
    }
    
    [self commitConfiguration];
    
    [self resetFocusPoint];
    [self resetZoom];
}

- (void)resetFlashMode
{
    _photoFlashMode = PGCameraFlashModeOff;
    _videoFlashMode = PGCameraFlashModeOff;
    self.currentFlashMode = PGCameraFlashModeOff;
}

- (PGCameraMode)currentMode
{
    return _currentMode;
}

- (void)setCurrentMode:(PGCameraMode)mode
{
    NSAssert([[PGCameraCaptureSession cameraQueue] isCurrentQueue], @"[[PGCameraCaptureSession cameraQueue] isCurrentQueue]");
    
    if (_kyoChatClipToken != nil)
        return;

    _kyoAppliedChatProfile = nil;
    _kyoRestoreOnNextChatClip = false;
    _currentMode = mode;
    
    [self beginConfiguration];
    
    [self resetFocusPoint];
    
    switch (mode)
    {
        case PGCameraModePhoto:
        case PGCameraModeSquarePhoto:
        case PGCameraModePhotoScan:
        {
            [self _removeAudioInputEndAudioSession:true];
            self.sessionPreset = AVCaptureSessionPresetPhoto;
            [self setFrameRate:0 forDevice:_videoDevice];
            
            if (mode == PGCameraModePhotoScan) {
                [self setCurrentCameraPosition:PGCameraPositionRear];
            }
        }
            break;
            
        case PGCameraModeVideo:
        case PGCameraModeSquareVideo:
        case PGCameraModeSquareSwing:
        {
            self.sessionPreset = AVCaptureSessionPresetInputPriority;
            // KYOGRAM: Restore the default camera frame rate instead of comparing mode to 30.
            NSInteger stockFrameRate = PGCameraFrameRate;
            bool applied = [self _kyoApplyChatVideoProfileToDevice:_videoDevice defaultFrameRate:stockFrameRate];
            if (!applied)
                [self switchToBestVideoFormatForDevice:_videoDevice];
            [self _addAudioInputRequestAudioSession:true];
            if (!applied)
                [self setFrameRate:stockFrameRate forDevice:_videoDevice];
        }
            break;
            
        default:
            break;
    }
    
    [self _enableLowLightBoost];
    [self _enableVideoStabilization];
    
    [self resetZoom];
    
    [self commitConfiguration];
    
    if (mode == PGCameraModePhotoScan) {
        if (_rectangleDetector == nil) {
            _rectangleDetector = [[PGRectangleDetector alloc] init];
        }
    } else {
        _rectangleDetector = nil;
    }
}

+ (bool)kyoSupportsChatVideoProfile:(PGKyoChatVideoProfile *)profile position:(PGCameraPosition)position
{
    if (profile == nil || (position != PGCameraPositionFront && position != PGCameraPositionRear))
        return false;
    return KyoChatVideoFormatForDevice([self _deviceWithCameraPosition:position], profile) != nil;
}

- (PGKyoChatVideoProfile *)_kyoChatProfileForDevice:(AVCaptureDevice *)device
{
    if (device == nil)
        return nil;
    switch (device.position) {
        case AVCaptureDevicePositionFront: return _kyoFrontChatProfile;
        case AVCaptureDevicePositionBack: return _kyoRearChatProfile;
        default: return nil;
    }
}

- (bool)_kyoApplyChatVideoProfileToDevice:(AVCaptureDevice *)device defaultFrameRate:(NSInteger)stockRate
{
    if (_kyoChatClipToken != nil)
        return false;
    _kyoAppliedChatProfile = nil;
    if (_kyoChatVideoOwner == nil || _currentMode != PGCameraModeVideo || _movieWriter != nil
        || device == nil || device != _videoInput.device || ![self.inputs containsObject:_videoInput])
        return false;

    PGKyoChatVideoProfile *profile = [self _kyoChatProfileForDevice:device];
    AVCaptureDeviceFormat *format = KyoChatVideoFormatForDevice(device, profile);
    if (format == nil || ![self canSetSessionPreset:AVCaptureSessionPresetInputPriority]
        || ![device lockForConfiguration:NULL])
        return false;

    AVCaptureDeviceFormat *previousFormat = device.activeFormat;
    CMTime previousMin = device.activeVideoMinFrameDuration;
    CMTime previousMax = device.activeVideoMaxFrameDuration;
    bool applied = false;
    @try {
        device.activeFormat = format;
        CMTime duration = CMTimeMake(1, profile.fps);
        device.activeVideoMinFrameDuration = duration;
        device.activeVideoMaxFrameDuration = duration;
        applied = device.activeFormat == format
            && CMTimeCompare(device.activeVideoMinFrameDuration, duration) == 0
            && CMTimeCompare(device.activeVideoMaxFrameDuration, duration) == 0;
    } @catch (__unused NSException *exception) {
        applied = false;
    }
    if (!applied) {
        @try {
            device.activeFormat = previousFormat;
            device.activeVideoMinFrameDuration = previousMin;
            device.activeVideoMaxFrameDuration = previousMax;
        } @catch (__unused NSException *exception) {
            // The caller falls back to the stock session/device configuration.
        }
    }
    [device unlockForConfiguration];
    if (applied) {
        _kyoAppliedChatProfile = profile;
        _kyoDefaultFrameRate = stockRate;
        _frameRate = profile.fps;
    }
    return applied;
}

- (void)kyoSetChatVideoProfilesForOwner:(NSUUID *)owner front:(PGKyoChatVideoProfile *)front rear:(PGKyoChatVideoProfile *)rear
{
    NSAssert([[PGCameraCaptureSession cameraQueue] isCurrentQueue], @"Chat capture profiles are session-queue confined");
    const bool replacingOwner = _kyoChatVideoOwner != nil && ![_kyoChatVideoOwner isEqual:owner];
    _kyoChatVideoOwner = owner;
    _kyoFrontChatProfile = front;
    _kyoRearChatProfile = rear;
    if (replacingOwner && _kyoChatClipToken != nil) {
        [self kyoAbortChatVideoForCaptureStop];
        return;
    }
    if (!_initialized || _currentMode != PGCameraModeVideo || _videoDevice == nil)
        return;

    const bool previouslyApplied = _kyoAppliedChatProfile != nil;
    const bool supports = KyoChatVideoFormatForDevice(_videoDevice, [self _kyoChatProfileForDevice:_videoDevice]) != nil;
    KyoChatCameraLeaseAction action = KyoChatCameraChooseLeaseAction(
        _kyoChatClipToken != nil || _movieWriter != nil, true, supports, previouslyApplied
    );
    if (action == KyoChatCameraLeaseRestoreStock) {
        [self _kyoRestoreChatVideoDefaultIfNeeded];
    } else if (action == KyoChatCameraLeaseApplyProfile) {
        NSInteger stockRate = previouslyApplied ? _kyoDefaultFrameRate : _frameRate;
        [self beginConfiguration];
        const bool applied = [self _kyoApplyChatVideoProfileToDevice:_videoDevice defaultFrameRate:stockRate];
        if (!applied && previouslyApplied) {
            [self switchToBestVideoFormatForDevice:_videoDevice];
            [self setFrameRate:stockRate forDevice:_videoDevice];
        }
        [self commitConfiguration];
        if (applied || previouslyApplied) {
            [self _enableLowLightBoost];
            [self _enableVideoStabilization];
        }
    }
}

- (void)kyoClearChatVideoProfilesForOwner:(NSUUID *)owner
{
    NSAssert([[PGCameraCaptureSession cameraQueue] isCurrentQueue], @"Chat capture profiles are session-queue confined");
    if (![_kyoChatVideoOwner isEqual:owner])
        return;

    _kyoChatVideoOwner = nil;
    _kyoFrontChatProfile = nil;
    _kyoRearChatProfile = nil;
    if (_kyoChatClipToken != nil)
        [self kyoAbortChatVideoForCaptureStop];
    else
        [self _kyoRestoreChatVideoDefaultIfNeeded];
}

- (void)_kyoRestoreChatVideoDefaultIfNeeded
{
    if (KyoChatCameraChooseLeaseAction(_kyoChatClipToken != nil || _movieWriter.isRecording, false, false,
                                        _kyoAppliedChatProfile != nil) == KyoChatCameraLeaseRestoreStock
        && _currentMode == PGCameraModeVideo && _videoDevice != nil
        && _videoDevice == _videoInput.device && [self.inputs containsObject:_videoInput]) {
        [self beginConfiguration];
        _kyoAppliedChatProfile = nil;
        [self switchToBestVideoFormatForDevice:_videoDevice];
        [self setFrameRate:_kyoDefaultFrameRate forDevice:_videoDevice];
        [self commitConfiguration];
        [self _enableLowLightBoost];
        [self _enableVideoStabilization];
    }
}

- (void)switchToBestVideoFormatForDevice:(AVCaptureDevice *)device
{
    __unused bool preferZoomableFormat = [self hasTelephotoCamera] || [self hasUltrawideCamera];
    [self _reconfigureDevice:device withBlock:^(AVCaptureDevice *device)
    {
        NSArray *availableFormats = device.formats;
        AVCaptureDeviceFormat *preferredFormat = nil;
        NSMutableArray *maybeFormats = nil;
        bool hasSecondaryZoomLevels = false;
        int32_t maxWidth = 0;
        int32_t maxHeight = 0;
        for (AVCaptureDeviceFormat *format in availableFormats)
        {
            if (![format.mediaType isEqualToString:@"vide"] || [[format valueForKey:@"isPhotoFormat"] boolValue])
                continue;
            
            CMVideoDimensions dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription);
            if (dimensions.width >= maxWidth && dimensions.width <= 1920 && dimensions.height >= maxHeight && dimensions.height <= 1080)
            {
                if (dimensions.width > maxWidth) {
                    hasSecondaryZoomLevels = false;
                    maybeFormats = [[NSMutableArray alloc] init];
                }
                FourCharCode mediaSubType = CMFormatDescriptionGetMediaSubType(format.formatDescription);
                if (mediaSubType == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)
                {
                    maxWidth = dimensions.width;
                    
                    NSArray *rateRanges = format.videoSupportedFrameRateRanges;
                    bool supportedRate = true;
                    for (AVFrameRateRange *range in rateRanges)
                    {
                        if (range.maxFrameRate > 60)
                        {
                            supportedRate = false;
                            break;
                        }
                    }
                    
                    if (supportedRate) {
                        if (@available(iOS 16.0, *)) {
                            if (format.secondaryNativeResolutionZoomFactors.count > 0) {
                                hasSecondaryZoomLevels = true;
                                [maybeFormats addObject:format];
                            } else if (!hasSecondaryZoomLevels) {
                                [maybeFormats addObject:format];
                            }
                        } else {
                            if (!hasSecondaryZoomLevels) {
                                [maybeFormats addObject:format];
                            }
                        }
                    }
                }
            }
        }
        
        preferredFormat = maybeFormats.lastObject;
        
        [device setActiveFormat:preferredFormat];
    }];
}

- (void)requestAudioSession
{
    if (_hasAudioSession)
        return;
    
    _hasAudioSession = true;
    [_audioSessionQueue dispatchSync:^
    {
        [_currentAudioSession setDisposable:[[LegacyComponentsGlobals provider] requestAudioSession:TGAudioSessionTypePlayAndRecord activated:nil interrupted:nil]];
    }];
}

- (void)endAudioSession
{
    _hasAudioSession = false;
    SMetaDisposable *currentAudioSession = _currentAudioSession;
    [_audioSessionQueue dispatch:^
    {
        [currentAudioSession setDisposable:nil];
    }];
}

- (void)_enableLowLightBoost
{
    [self _reconfigureDevice:_videoDevice withBlock:^(AVCaptureDevice *device)
    {
        if (device.isLowLightBoostSupported)
            device.automaticallyEnablesLowLightBoostWhenAvailable = _kyoAppliedChatProfile == nil;
    }];
}

- (void)_enableVideoStabilization
{
    AVCaptureConnection *videoConnection = [_videoOutput connectionWithMediaType:AVMediaTypeVideo];
    if (videoConnection.supportsVideoStabilization) {
        if (iosMajorVersion() >= 13) {
            videoConnection.preferredVideoStabilizationMode = AVCaptureVideoStabilizationModeCinematicExtended;
        } else {
            videoConnection.preferredVideoStabilizationMode = AVCaptureVideoStabilizationModeCinematic;
        }
    }
}

- (void)_addAudioInputRequestAudioSession:(bool)requestAudioSession
{
    if (_audioDevice != nil)
        return;
    
    AVCaptureDevice *audioDevice = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeAudio];
    
    NSError *error = nil;
    if (audioDevice != nil)
    {
        _audioDevice = audioDevice;
        AVCaptureDeviceInput *audioInput = [AVCaptureDeviceInput deviceInputWithDevice:_audioDevice error:&error];
        if ([self canAddInput:audioInput])
        {
            [self addInput:audioInput];
            _audioInput = audioInput;
        }
    }
    
    AVCaptureAudioDataOutput *audioOutput = [[AVCaptureAudioDataOutput alloc] init];
    if ([self canAddOutput:audioOutput])
    {
        [audioOutput setSampleBufferDelegate:self queue:_audioQueue];
        [self addOutput:audioOutput];
        _audioOutput = audioOutput;
    }
    
    if (requestAudioSession)
        [self requestAudioSession];
}

- (void)_removeAudioInputEndAudioSession:(bool)endAudioSession
{
    if (_audioDevice == nil)
        return;
    
    [self removeInput:_audioInput];
    _audioInput = nil;
    
    [_audioOutput setSampleBufferDelegate:nil queue:[SQueue mainQueue]._dispatch_queue];
    [self removeOutput:_audioOutput];
    _audioOutput = nil;
    
    _audioDevice = nil;
    
    if (endAudioSession)
        [self endAudioSession];
}

#pragma mark - Zoom

- (bool)hasUltrawideCamera {
    if (@available(iOS 13.0, *)) {
        if (self.videoDevice.isVirtualDevice && self.videoDevice.constituentDevices.firstObject.deviceType == AVCaptureDeviceTypeBuiltInUltraWideCamera) {
            return true;
        }
    }
    return false;
}

- (bool)hasTelephotoCamera {
    if (@available(iOS 13.0, *)) {
        if (self.videoDevice.isVirtualDevice && self.videoDevice.constituentDevices.lastObject.deviceType == AVCaptureDeviceTypeBuiltInTelephotoCamera) {
            return true;
        }
    }
    return false;
}

- (CGFloat)zoomLevel
{
    if (![self.videoDevice respondsToSelector:@selector(videoZoomFactor)])
        return 1.0f;

    if (@available(iOS 13.0, *)) {
        if (self.videoDevice.isVirtualDevice) {
            CGFloat backingLevel = self.videoDevice.videoZoomFactor;
            CGFloat realLevel = backingLevel;

            NSArray *marks = self.videoDevice.virtualDeviceSwitchOverVideoZoomFactors;
            if (marks.count == 2) {
                CGFloat firstMark = [marks.firstObject floatValue];
                CGFloat secondMark = [marks.lastObject floatValue];

                if (backingLevel < firstMark) {
                    realLevel = 0.5 + 0.5 * (backingLevel - 1.0) / (firstMark - 1.0);
                } else if (backingLevel < secondMark) {
                    realLevel = 1.0 + ([self secondMarkZoomValue] - 1.0) * (backingLevel - firstMark) / (secondMark - firstMark);
                } else {
                    realLevel = [self secondMarkZoomValue] + 6.0 * (backingLevel - secondMark) / (self.maxZoomLevel - secondMark);
                }
            } else if (marks.count == 1) {
                CGFloat mark = [marks.firstObject floatValue];
                if ([self hasTelephotoCamera]) {
                    if (backingLevel < mark) {
                        realLevel = 1.0 + 1.0 * (backingLevel - 1.0) / (mark - 1.0);
                    } else {
                        realLevel = 2.0 + 6.0 * (backingLevel - mark) / (self.maxZoomLevel - mark);
                    }
                } else if ([self hasUltrawideCamera]) {
                    if (backingLevel < mark) {
                        realLevel = 0.5 + 0.5 * (backingLevel - 1.0) / (mark - 1.0);
                    } else {
                        realLevel = 1.0 + 7.0 * (backingLevel - mark) / (self.maxZoomLevel - mark);
                    }
                }
            }

            return realLevel;
        }
    }
    
    return self.videoDevice.videoZoomFactor;
}

- (CGFloat)minZoomLevel {
    if (self.hasUltrawideCamera) {
        return 0.5;
    }
    return 1.0;
}

- (CGFloat)maxZoomLevel {
    return MIN(16.0f, self.videoDevice.activeFormat.videoMaxZoomFactor);
}

- (void)resetZoom {
    [self setZoomLevel:1.0];
}

- (void)setZoomLevel:(CGFloat)zoomLevel {
    [self setZoomLevel:zoomLevel animated:false];
}

- (CGFloat)secondMarkZoomValue {
    if (self.zoomLevels.count > 2) {
        return self.zoomLevels.lastObject.doubleValue;
    } else {
        return 2.0;
    }
}

- (void)setZoomLevel:(CGFloat)zoomLevel animated:(bool)animated
{
    if (![self.videoDevice respondsToSelector:@selector(setVideoZoomFactor:)])
        return;
    
    __weak PGCameraCaptureSession *weakSelf = self;
    [self _reconfigureDevice:self.videoDevice withBlock:^(AVCaptureDevice *device)
    {
        __strong PGCameraCaptureSession *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        
        CGFloat level = zoomLevel;
        CGFloat backingLevel = zoomLevel;
        if (@available(iOS 13.0, *)) {
            if (device.isVirtualDevice) {
                NSArray *marks = device.virtualDeviceSwitchOverVideoZoomFactors;
                if (marks.count == 2) {
                    CGFloat firstMark = [marks.firstObject floatValue];
                    CGFloat secondMark = [marks.lastObject floatValue];
                    if (level < 1.0) {
                        level = MAX(0.5, level);
                        backingLevel = 1.0 + ((level - 0.5) / 0.5) * (firstMark - 1.0);
                    } else if (zoomLevel < [self secondMarkZoomValue]) {
                        backingLevel = firstMark + ((level - 1.0) / ([self secondMarkZoomValue] - 1.0)) * (secondMark - firstMark);
                    } else {
                        backingLevel = secondMark + ((level - [self secondMarkZoomValue]) / 6.0) * (self.maxZoomLevel - secondMark);
                    }
                } else if (marks.count == 1) {
                    CGFloat mark = [marks.firstObject floatValue];
                    if ([self hasTelephotoCamera]) {
                        if (zoomLevel < 2.0) {
                            backingLevel = 1.0 + ((level - 1.0) / 1.0) * (mark - 1.0);
                        } else {
                            backingLevel = mark + ((level - 2.0) / 6.0) * (self.maxZoomLevel - mark);
                        }
                    } else if ([self hasUltrawideCamera]) {
                        if (level < 1.0) {
                            level = MAX(0.5, level);
                            backingLevel = 1.0 + ((level - 0.5) / 0.5) * (mark - 1.0);
                        } else {
                            backingLevel = mark + ((level - 1.0) / 7.0) * (self.maxZoomLevel - mark);
                        }
                    }
                }
            }
        }
        CGFloat finalLevel =  MAX(1.0, MIN([strongSelf maxZoomLevel], backingLevel));
        if (animated) {
            bool zoomingIn = finalLevel > self.videoDevice.videoZoomFactor;
            bool needsCrossfade = level >= 1.0;
            POPSpringAnimation *animation = [POPSpringAnimation new];
            animation.property = [POPAnimatableProperty propertyWithName:@"zoom" initializer:^(POPMutableAnimatableProperty *prop)
            {
                prop.readBlock = ^(PGCameraCaptureSession *session, CGFloat values[])
                {
                    if (session != nil) {
                        values[0] = session.videoDevice.videoZoomFactor;
                    }
                };
                
                prop.writeBlock = ^(PGCameraCaptureSession *session, const CGFloat values[])
                {
                    if (session != nil) {
                        if ((zoomingIn && values[0] > finalLevel - 0.015) || (!zoomingIn && values[0] < finalLevel + 0.015)) {
                            if (needsCrossfade && session.crossfadeNeeded != nil)
                                session.crossfadeNeeded();
                        }
                        [session _reconfigureDevice:session->_videoDevice withBlock:^(AVCaptureDevice *device) {
                            device.videoZoomFactor = values[0];
                        }];
                    }
                };
                
                prop.threshold = 0.03f;
            }];
            animation.fromValue = @(self.videoDevice.videoZoomFactor);
            animation.toValue = @(finalLevel);
            animation.springSpeed = 14;
            animation.springBounciness = 1;
            [self pop_addAnimation:animation forKey:@"zoom"];
        } else {
            device.videoZoomFactor = finalLevel;
        }
    }];
}

- (bool)isZoomAvailable
{
    return [PGCameraCaptureSession _isZoomAvailableForDevice:self.videoDevice];
}

+ (bool)_isZoomAvailableForDevice:(AVCaptureDevice *)device
{
    if (![device respondsToSelector:@selector(setVideoZoomFactor:)])
        return false;
    
    if (device.position == AVCaptureDevicePositionFront)
        return false;
    
    return true;
}

#pragma mark - Focus and Exposure

- (void)resetFocusPoint
{
    const CGPoint centerPoint = CGPointMake(0.5f, 0.5f);
    [self setFocusPoint:centerPoint focusMode:AVCaptureFocusModeContinuousAutoFocus exposureMode:AVCaptureExposureModeContinuousAutoExposure monitorSubjectAreaChange:false];
}

- (void)setFocusPoint:(CGPoint)point focusMode:(AVCaptureFocusMode)focusMode exposureMode:(AVCaptureExposureMode)exposureMode monitorSubjectAreaChange:(bool)monitorSubjectAreaChange
{
    [self _reconfigureDevice:self.videoDevice withBlock:^(AVCaptureDevice *device)
    {
        _focusPoint = point;
        
        if ([device isExposurePointOfInterestSupported] && [device isExposureModeSupported:exposureMode])
        {
            [device setExposurePointOfInterest:point];
            [device setExposureMode:exposureMode];
        }
        if ([device isFocusPointOfInterestSupported] && [device isFocusModeSupported:focusMode])
        {
            [device setFocusPointOfInterest:point];
            [device setFocusMode:focusMode];
        }

        [device setSubjectAreaChangeMonitoringEnabled:monitorSubjectAreaChange];
        
        if ([device respondsToSelector:@selector(exposureTargetBias)])
        {
            if (fabsf(device.exposureTargetBias) > FLT_EPSILON)
                [device setExposureTargetBias:0.0f completionHandler:nil];
        }
    }];
}

- (void)setExposureTargetBias:(CGFloat)bias
{
    [self _reconfigureDevice:self.videoDevice withBlock:^(AVCaptureDevice *device)
    {
        CGFloat value = 0.0f;
        CGFloat extremum = (bias >= 0) ? device.maxExposureTargetBias : device.minExposureTargetBias;
        value = fabs(bias) * extremum * 0.85f;
        
        [device setExposureTargetBias:(float)value completionHandler:nil];
    }];
}

#pragma mark - Flash

- (AVCaptureFlashMode)currentDeviceFlashMode {
    return [PGCameraCaptureSession _deviceFlashModeForCameraFlashMode:self.currentFlashMode];
}

- (PGCameraFlashMode)currentFlashMode
{
    switch (self.currentMode)
    {
        case PGCameraModeVideo:
        case PGCameraModeSquareVideo:
        case PGCameraModeSquareSwing:
            return _videoFlashMode;
            
        default:
            return _photoFlashMode;
    }
}

- (void)setCurrentFlashMode:(PGCameraFlashMode)mode
{
    [self _reconfigureDevice:self.videoDevice withBlock:^(AVCaptureDevice *device)
    {
        switch (self.currentMode)
        {
            case PGCameraModeVideo:
            case PGCameraModeSquareVideo:
            case PGCameraModeSquareSwing:
            {
                AVCaptureTorchMode torchMode = [PGCameraCaptureSession _deviceTorchModeForCameraFlashMode:mode];
                if (device.hasTorch && [device isTorchModeSupported:torchMode])
                {
                    _videoFlashMode = mode;
                    if (mode != PGCameraFlashModeAuto)
                    {
                        device.torchMode = torchMode;
                    }
                    else
                    {
                        device.torchMode = AVCaptureTorchModeOff;
                        
                        AVCaptureFlashMode flashMode = [PGCameraCaptureSession _deviceFlashModeForCameraFlashMode:mode];
                        if (device.hasFlash && [device isFlashModeSupported:flashMode])
                            device.flashMode = flashMode;
                    }
                }
                else if (mode == PGCameraFlashModeAuto && self.alwaysSetFlash)
                {
                    AVCaptureFlashMode flashMode = [PGCameraCaptureSession _deviceFlashModeForCameraFlashMode:mode];
                    if (device.hasFlash && [device isFlashModeSupported:flashMode])
                        device.flashMode = flashMode;
                }
            }
                break;
                
            default:
            {
                AVCaptureFlashMode flashMode = [PGCameraCaptureSession _deviceFlashModeForCameraFlashMode:mode];
                if (device.hasFlash && [device isFlashModeSupported:flashMode])
                {
                    _photoFlashMode = mode;
                    device.flashMode = flashMode;
                }
            }
                break;
        }
    }];
}

+ (AVCaptureFlashMode)_deviceFlashModeForCameraFlashMode:(PGCameraFlashMode)mode
{
    switch (mode)
    {
        case PGCameraFlashModeAuto:
            return AVCaptureFlashModeAuto;
            
        case PGCameraFlashModeOn:
            return AVCaptureFlashModeOn;
            
        default:
            return AVCaptureFlashModeOff;
    }
}

+ (AVCaptureTorchMode)_deviceTorchModeForCameraFlashMode:(PGCameraFlashMode)mode
{
    switch (mode)
    {
        case PGCameraFlashModeAuto:
            return AVCaptureTorchModeAuto;
            
        case PGCameraFlashModeOn:
            return AVCaptureTorchModeOn;
            
        default:
            return AVCaptureTorchModeOff;
    }
}

#pragma mark - Position

- (PGCameraPosition)currentCameraPosition
{
    if (_videoDevice != nil)
        return [PGCameraCaptureSession _cameraPositionForDevicePosition:_videoDevice.position];
    
    return PGCameraPositionUndefined;
}

- (void)setCurrentCameraPosition:(PGCameraPosition)position
{
    NSAssert([[PGCameraCaptureSession cameraQueue] isCurrentQueue], @"[[PGCameraCaptureSession cameraQueue] isCurrentQueue]");
    bool hasChatProfiles = _kyoChatVideoOwner != nil;
    if (_kyoChatClipToken != nil)
        return;
    AVCaptureDevice *deviceForTargetPosition = [PGCameraCaptureSession _deviceWithCameraPosition:position];
    if ([_videoDevice isEqual:deviceForTargetPosition])
        return;
 
    NSError *error;
    AVCaptureDeviceInput *newVideoInput = [[AVCaptureDeviceInput alloc] initWithDevice:deviceForTargetPosition error:&error];
    
    if (newVideoInput != nil)
    {
        [self resetFocusPoint];
        
        [self beginConfiguration];
        
        [self removeInput:_videoInput];
        if ([self canAddInput:newVideoInput])
        {
            [self addInput:newVideoInput];
            _videoInput = newVideoInput;
        }
        else
        {
            [self addInput:_videoInput];
            if (hasChatProfiles) {
                [self commitConfiguration];
                return;
            }
        }
        
        bool kyoApplied = false;
        if (hasChatProfiles)
            _videoDevice = _videoInput.device;
        if (self.currentMode == PGCameraModeVideo) {
            kyoApplied = [self _kyoApplyChatVideoProfileToDevice:deviceForTargetPosition defaultFrameRate:PGCameraFrameRate];
            if (!kyoApplied)
                [self switchToBestVideoFormatForDevice:deviceForTargetPosition];
            [self _removeAudioInputEndAudioSession:false];
            [self _addAudioInputRequestAudioSession:false];
        }
        
        [self commitConfiguration];
        
        if (!kyoApplied) {
            if (self.currentMode == PGCameraModeVideo || self.currentMode == PGCameraModeSquareVideo || self.currentMode == PGCameraModeSquareSwing)
                [self setFrameRate:PGCameraFrameRate forDevice:deviceForTargetPosition];
            else
                [self setFrameRate:0 forDevice:deviceForTargetPosition];
        }
    }
    
    if (hasChatProfiles && newVideoInput == nil)
        return;
    _videoDevice = deviceForTargetPosition;
    [self resetZoom];
    
    [self setCurrentFlashMode:self.currentFlashMode];
    
    [self _enableLowLightBoost];
    [self _enableVideoStabilization];
}

+ (AVCaptureDevice *)_deviceWithCameraPosition:(PGCameraPosition)position
{
    return [self _deviceWithPosition:[self _devicePositionForCameraPosition:position]];
}

+ (AVCaptureDevice *)_deviceWithPosition:(AVCaptureDevicePosition)position
{
    if (@available(iOS 13.0, *)) {
        if (position != AVCaptureDevicePositionFront) {
            AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithDeviceType:AVCaptureDeviceTypeBuiltInTripleCamera mediaType:AVMediaTypeVideo position:position];
            if (device == nil) {
                device = [AVCaptureDevice defaultDeviceWithDeviceType:AVCaptureDeviceTypeBuiltInDualCamera mediaType:AVMediaTypeVideo position:position];
            }
            if (device == nil) {
                device = [AVCaptureDevice defaultDeviceWithDeviceType:AVCaptureDeviceTypeBuiltInDualWideCamera mediaType:AVMediaTypeVideo position:position];
            }
            if (device != nil) {
                return device;
            }
        }
    }
    
    NSArray *devices = [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo];
    for (AVCaptureDevice *device in devices)
    {
        if (device.position == position)
            return device;
    }
    return nil;
}

+ (PGCameraPosition)_cameraPositionForDevicePosition:(AVCaptureDevicePosition)position
{
    switch (position)
    {
        case AVCaptureDevicePositionBack:
            return PGCameraPositionRear;
            
        case AVCaptureDevicePositionFront:
            return PGCameraPositionFront;
            
        default:
            return PGCameraPositionUndefined;
    }
}

+ (AVCaptureDevicePosition)_devicePositionForCameraPosition:(PGCameraPosition)position
{
    switch (position)
    {
        case PGCameraPositionRear:
            return AVCaptureDevicePositionBack;
            
        case PGCameraPositionFront:
            return AVCaptureDevicePositionFront;
            
        default:
            return AVCaptureDevicePositionUnspecified;
    }
}

#pragma mark - Configuration

- (void)_reconfigureDevice:(AVCaptureDevice *)device withBlock:(void (^)(AVCaptureDevice *device))block
{
    if (block == nil)
        return;
    
    NSError *error = nil;
    [device lockForConfiguration:&error];
    block(device);
    [device unlockForConfiguration];
    
    if (error != nil)
        TGLegacyLog(@"ERROR: failed to reconfigure camera: %@", error);
}

- (void)setFrameRate:(NSInteger)frameRate forDevice:(AVCaptureDevice *)videoDevice
{
    _frameRate = frameRate;
    
    if ([videoDevice respondsToSelector:@selector(setActiveVideoMinFrameDuration:)] &&
        [videoDevice respondsToSelector:@selector(setActiveVideoMaxFrameDuration:)])
    {
        if (_frameRate > 0)
        {
            NSInteger maxFrameRate = PGCameraFrameRate;
            if (videoDevice.activeFormat.videoSupportedFrameRateRanges.count > 0)
            {
                AVFrameRateRange *range = self.videoDevice.activeFormat.videoSupportedFrameRateRanges.firstObject;
                if (range.maxFrameRate < maxFrameRate)
                    maxFrameRate = (NSInteger)range.maxFrameRate;
            }
            
            [self _reconfigureDevice:videoDevice withBlock:^(AVCaptureDevice *device)
            {
                [device setActiveVideoMinFrameDuration:CMTimeMake(1, (int32_t)maxFrameRate)];
                [device setActiveVideoMaxFrameDuration:CMTimeMake(1, (int32_t)maxFrameRate)];
            }];
        }
        else
        {
            [self _reconfigureDevice:videoDevice withBlock:^(AVCaptureDevice *device)
            {
                [device setActiveVideoMinFrameDuration:kCMTimeInvalid];
                [device setActiveVideoMaxFrameDuration:kCMTimeInvalid];
            }];
        }
    }
}

- (NSInteger)frameRate
{
    return _frameRate;
}

#pragma mark - 

- (void)startVideoRecordingWithOrientation:(AVCaptureVideoOrientation)orientation mirrored:(bool)mirrored completion:(void (^)(NSURL *outputURL, CGAffineTransform transform, CGSize dimensions, NSTimeInterval duration, bool success))completion
{
    if (_kyoChatClipToken != nil || _movieWriter.isRecording)
        return;
    if (_kyoAppliedChatProfile != nil && (!self.isRunning || self.isInterrupted || _videoInput == nil
                                           || _videoInput.device != _videoDevice || ![self.inputs containsObject:_videoInput])) {
        if (completion != nil)
            TGDispatchOnMainThread(^{ completion(nil, CGAffineTransformIdentity, CGSizeZero, 0.0, false); });
        return;
    }
    if (_kyoRestoreOnNextChatClip && self.isRunning) {
        _kyoRestoreOnNextChatClip = false;
        [self _kyoRestoreChatVideoDefaultIfNeeded];
    }

    if (_videoFlashMode == PGCameraFlashModeAuto)
    {
        [self _reconfigureDevice:self.videoDevice withBlock:^(AVCaptureDevice *device)
        {
            AVCaptureTorchMode torchMode = [PGCameraCaptureSession _deviceTorchModeForCameraFlashMode:PGCameraFlashModeAuto];
            if (device.hasTorch && [device isTorchModeSupported:torchMode])
                device.torchMode = torchMode;
        }];
    }
    
    _captureVideoOrientation = orientation;
    _captureMirrored = mirrored;
    
    [self _kyoStartVideoWriterWithOrientation:orientation mirrored:mirrored completion:completion];
}

- (void)_kyoStartVideoWriterWithOrientation:(AVCaptureVideoOrientation)orientation mirrored:(bool)mirrored completion:(void (^)(NSURL *, CGAffineTransform, CGSize, NSTimeInterval, bool))completion
{
    NSDictionary *videoSettings = [_videoOutput recommendedVideoSettingsForAssetWriterWithOutputFileType:AVFileTypeMPEG4];
    if (_kyoAppliedChatProfile != nil) {
        NSInteger width = [videoSettings[AVVideoWidthKey] integerValue];
        NSInteger height = [videoSettings[AVVideoHeightKey] integerValue];
        CMTime duration = CMTimeMake(1, _kyoAppliedChatProfile.fps);
        AVCaptureDeviceFormat *activeFormat = _videoDevice.activeFormat;
        const bool validActiveFormat = activeFormat != nil && _videoDevice == _videoInput.device
            && KyoChatVideoFormatForDevice(_videoDevice, _kyoAppliedChatProfile) == activeFormat
            && CMTimeCompare(_videoDevice.activeVideoMinFrameDuration, duration) == 0
            && CMTimeCompare(_videoDevice.activeVideoMaxFrameDuration, duration) == 0;
        if (!validActiveFormat || MAX(width, height) != _kyoAppliedChatProfile.width || MIN(width, height) != _kyoAppliedChatProfile.height) {
            // The real device and video output must agree before allocating the writer.
            [self _kyoRestoreChatVideoDefaultIfNeeded];
            videoSettings = [_videoOutput recommendedVideoSettingsForAssetWriterWithOutputFileType:AVFileTypeMPEG4];
        }
    }
    NSDictionary *audioSettings = [_audioOutput recommendedAudioSettingsForAssetWriterWithOutputFileType:AVFileTypeMPEG4];

    const bool customFormat = _kyoAppliedChatProfile != nil;
    PGCameraMovieWriter *writer = [[PGCameraMovieWriter alloc] initWithVideoTransform:TGTransformForVideoOrientation(orientation, mirrored) videoOutputSettings:videoSettings audioOutputSettings:audioSettings];
    _movieWriter = writer;
    if (!customFormat) {
        writer.finishedWithMovieAtURL = completion;
        [writer startRecording];
        return;
    }

    // Fence only explicitly configured clips, at allocation rather than
    // AVAssetWriter's asynchronously updated isRecording flag.
    NSUUID *token = [NSUUID UUID];
    NSUUID *owner = _kyoChatVideoOwner;
    _kyoChatClipToken = token;
    _kyoChatClipCancelled = false;
    self.kyoChatVideoClipState = PGKyoChatVideoClipRecording;
    __weak PGCameraCaptureSession *weakSelf = self;
    void (^finish)(NSURL *, CGAffineTransform, CGSize, NSTimeInterval, bool) =
    ^(NSURL *url, CGAffineTransform transform, CGSize dimensions, NSTimeInterval duration, bool writerSucceeded) {
        [[PGCameraCaptureSession cameraQueue] dispatch:^{
            PGCameraCaptureSession *strongSelf = weakSelf;
            if (strongSelf == nil || ![strongSelf->_kyoChatClipToken isEqual:token])
                return;
            const bool success = KyoChatCameraAcceptClip([strongSelf->_kyoChatVideoOwner isEqual:owner],
                                                           strongSelf->_kyoChatClipCancelled, writerSucceeded);
            strongSelf->_kyoChatClipToken = nil;
            strongSelf->_movieWriter = nil;
            strongSelf.kyoChatVideoClipState = PGKyoChatVideoClipIdle;
            [strongSelf _kyoFinishChatVideoConfigurationRestoringStock:!success];
            if (completion != nil) {
                TGDispatchOnMainThread(^{
                    completion(success ? url : nil, success ? transform : CGAffineTransformIdentity,
                               success ? dimensions : CGSizeZero, success ? duration : 0.0, success);
                });
            }
        }];
    };
    writer.finishedWithMovieAtURL = finish;
    writer.kyoStartupFailed = ^{
        // A failed writer never restarts in a new owner or capture session.
        finish(nil, CGAffineTransformIdentity, CGSizeZero, 0.0, false);
    };
    [writer startRecording];
}

- (void)_kyoFinishChatVideoConfigurationRestoringStock:(bool)restoreStock
{
    _videoFlashMode = PGCameraFlashModeOff;
    if (_kyoResetAfterChatClip) {
        _kyoResetAfterChatClip = false;
        [self reset];
    } else if (restoreStock || _kyoChatVideoOwner == nil) {
        if (self.isRunning)
            [self _kyoRestoreChatVideoDefaultIfNeeded];
        else
            _kyoRestoreOnNextChatClip = true;
    }
}

- (bool)kyoStageChatVideoForDelay:(NSTimeInterval)delay begin:(void (^)(void))begin cancelled:(void (^)(void))cancelled
{
    NSAssert([[PGCameraCaptureSession cameraQueue] isCurrentQueue], @"Chat clips are session-queue confined");
    if (_kyoChatClipToken != nil)
        return true;
    if (_kyoAppliedChatProfile == nil || _kyoChatVideoOwner == nil || _kyoRestoreOnNextChatClip)
        return false;

    NSUUID *token = [NSUUID UUID];
    NSUUID *owner = _kyoChatVideoOwner;
    AVCaptureDeviceInput *input = _videoInput;
    _kyoChatClipToken = token;
    _kyoCancelStagedChatClip = [cancelled copy];
    self.kyoChatVideoClipState = PGKyoChatVideoClipStaged;
    __weak PGCameraCaptureSession *weakSelf = self;
    TGDispatchAfter(delay, [PGCameraCaptureSession cameraQueue]._dispatch_queue, ^{
        PGCameraCaptureSession *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        const bool sameGeneration = [strongSelf->_kyoChatClipToken isEqual:token];
        if (!KyoChatCameraCanBeginStagedClip(sameGeneration, [strongSelf->_kyoChatVideoOwner isEqual:owner],
                                               strongSelf.isRunning && !strongSelf.isInterrupted,
                                               input != nil && strongSelf->_videoInput == input && [strongSelf.inputs containsObject:input])) {
            if (sameGeneration)
                [strongSelf _kyoCancelStagedChatVideoRestoringStock:true];
            return;
        }
        strongSelf->_kyoCancelStagedChatClip = nil;
        strongSelf->_kyoChatClipToken = nil;
        // The synchronous camera-queue continuation either installs a writer token or takes the stock path.
        begin();
        if (strongSelf->_kyoChatClipToken == nil)
            strongSelf.kyoChatVideoClipState = PGKyoChatVideoClipIdle;
    });
    return true;
}

- (void)_kyoCancelStagedChatVideoRestoringStock:(bool)restoreStock
{
    void (^cancelled)(void) = _kyoCancelStagedChatClip;
    _kyoCancelStagedChatClip = nil;
    _kyoChatClipToken = nil;
    self.kyoChatVideoClipState = PGKyoChatVideoClipIdle;
    [self _kyoFinishChatVideoConfigurationRestoringStock:restoreStock];
    if (cancelled != nil)
        TGDispatchOnMainThread(cancelled);
}

- (void)kyoAbortChatVideoForCaptureStop
{
    if (_kyoCancelStagedChatClip != nil) {
        [self _kyoCancelStagedChatVideoRestoringStock:true];
        return;
    }
    if (_kyoChatClipToken == nil || _kyoChatClipCancelled)
        return;
    _kyoChatClipCancelled = true;
    self.kyoChatVideoClipState = PGKyoChatVideoClipFinishing;
    [_movieWriter kyoCancelOwnedClip];
}

- (void)stopVideoRecording
{
    if (_kyoCancelStagedChatClip != nil) {
        [self _kyoCancelStagedChatVideoRestoringStock:false];
        return;
    }
    if (_kyoChatClipToken != nil) {
        if (self.kyoChatVideoClipState != PGKyoChatVideoClipFinishing) {
            self.kyoChatVideoClipState = PGKyoChatVideoClipFinishing;
            // The writer's private queue will process this after startup.
            [_movieWriter stopRecordingWithCompletion:nil];
        }
        return;
    }
    if (!_movieWriter.isRecording)
        return;

    __weak PGCameraCaptureSession *weakSelf = self;
    [_movieWriter stopRecordingWithCompletion:^{
        PGCameraCaptureSession *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        strongSelf->_movieWriter = nil;
        strongSelf->_videoFlashMode = PGCameraFlashModeOff;
    }];
}

- (void)captureNextFrameCompletion:(void (^)(UIImage * image))completion
{
    dispatch_async(_videoQueue, ^
    {
        _captureNextFrame = true;
        self.capturedFrameCompletion = completion;
    });
}

#define clamp(a) (uint8_t)(a > 255 ? 255 : (a < 0 ? 0 : a))

- (UIImage *)imageFromSampleBuffer:(CMSampleBufferRef)sampleBuffer orientation:(UIImageOrientation)orientation
{
    CVImageBufferRef imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
    CVPixelBufferLockBaseAddress(imageBuffer,0);

    size_t width = CVPixelBufferGetWidth(imageBuffer);
    size_t height = CVPixelBufferGetHeight(imageBuffer);
    
    CIImage *coreImage = [CIImage imageWithCVPixelBuffer:imageBuffer];

    CIContext *ciContext = [CIContext contextWithOptions:nil];
    CGImageRef quartzImage = [ciContext createCGImage:coreImage fromRect:CGRectMake(0, 0, width, height)];
    UIImage *image = [[UIImage alloc] initWithCGImage:quartzImage scale:1.0 orientation:orientation];
    CGImageRelease(quartzImage);
    
    CVPixelBufferUnlockBaseAddress(imageBuffer, 0);
    return image;
}

static UIImageOrientation TGSnapshotOrientationForVideoOrientation(bool mirrored)
{
    return mirrored ? UIImageOrientationLeftMirrored : UIImageOrientationRight;
}

- (void)captureOutput:(AVCaptureOutput *)captureOutput didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection
{
    if (!self.isRunning)
        return;
    
    if (!CMSampleBufferDataIsReady(sampleBuffer))
    {
        TGLegacyLog(@"WARNING: camera sample buffer data is not ready, skipping");
        return;
    }
    
    if (self.outputSampleBuffer != nil)
    {
        CFRetain(sampleBuffer);
        self.outputSampleBuffer(sampleBuffer, connection);
        CFRelease(sampleBuffer);
    }
    
    if (_movieWriter.isRecording)
        [_movieWriter _processSampleBuffer:sampleBuffer];
    
    if (_rectangleDetector != nil) {
        CVImageBufferRef imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
        [_rectangleDetector detectRectangle:imageBuffer];
    }
    
    if (!_captureNextFrame || captureOutput != _videoOutput)
        return;

    _captureNextFrame = false;
    
    if (self.capturedFrameCompletion != nil)
    {
        CFRetain(sampleBuffer);
        void(^capturedFrameCompletion)(UIImage *image) = self.capturedFrameCompletion;
        self.capturedFrameCompletion = nil;
        
        [[SQueue concurrentDefaultQueue] dispatch:^
        {
            TGDispatchOnMainThread(^{
                if (self.requestPreviewIsMirrored != nil) {
                    bool mirrored = self.requestPreviewIsMirrored();
                    UIImageOrientation orientation = TGSnapshotOrientationForVideoOrientation(mirrored);
                    [[SQueue concurrentDefaultQueue] dispatch:^
                    {
                        UIImage *image = [self imageFromSampleBuffer:sampleBuffer orientation:orientation];
                        CFRelease(sampleBuffer);
                        capturedFrameCompletion(image);
                    }];
                }
            });
        }];
    }
}

#pragma mark - Metadata

- (void)captureOutput:(AVCaptureOutput *)output didOutputMetadataObjects:(NSArray<__kindof AVMetadataObject *> *)metadataObjects fromConnection:(AVCaptureConnection *)connection
{
    if (!self.isRunning || self.currentMode != PGCameraModePhoto)
        return;
    
    if ([metadataObjects.firstObject isKindOfClass:[AVMetadataMachineReadableCodeObject class]])
    {
        AVMetadataMachineReadableCodeObject *object = (AVMetadataMachineReadableCodeObject *)metadataObjects.firstObject;
        if (object.type == AVMetadataObjectTypeQRCode && object.stringValue.length > 0)
        {
            TGDispatchOnMainThread(^{
                if (self.recognizedQRCode != nil)
                    self.recognizedQRCode(object.stringValue, object);
            });
        }
    }
}

#pragma mark -

+ (SQueue *)cameraQueue
{
    static dispatch_once_t onceToken;
    static SQueue *queue = nil;
    dispatch_once(&onceToken, ^
    {
        queue = [[SQueue alloc] init];
    });
    
    return queue;
}

@end

#pragma clang diagnostic pop
