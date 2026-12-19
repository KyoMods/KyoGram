#import <AVFoundation/AVFoundation.h>

#import <LegacyComponents/PGCamera.h>

@class PGCameraMovieWriter;
@class PGRectangleDetector;
@class SQueue;

// ASTROGRAM: a requested, session-local ordinary chat video format.
@interface PGAstroChatVideoProfile : NSObject
@property (nonatomic, readonly) int32_t width;
@property (nonatomic, readonly) int32_t height;
@property (nonatomic, readonly) int32_t fps;
- (instancetype)initWithWidth:(int32_t)width height:(int32_t)height fps:(int32_t)fps NS_SWIFT_NAME(init(width:height:fps:));
@end

typedef enum {
    PGAstroChatVideoClipIdle,
    PGAstroChatVideoClipStaged,
    PGAstroChatVideoClipRecording,
    PGAstroChatVideoClipFinishing
} PGAstroChatVideoClipState;

@interface PGCameraCaptureSession : AVCaptureSession

@property (atomic, readonly) PGAstroChatVideoClipState astroChatVideoClipState;
- (void)astroAbortChatVideoForCaptureStop;
- (bool)astroStageChatVideoForDelay:(NSTimeInterval)delay begin:(void (^)(void))begin cancelled:(void (^)(void))cancelled;

@property (nonatomic, readonly) AVCaptureDevice *videoDevice;

@property (nonatomic, readonly) AVCapturePhotoOutput *imageOutput;
@property (nonatomic, readonly) AVCaptureVideoDataOutput *videoOutput;
@property (nonatomic, readonly) AVCaptureAudioDataOutput *audioOutput;
@property (nonatomic, readonly) AVCaptureMetadataOutput *metadataOutput;
@property (nonatomic, readonly) PGCameraMovieWriter *movieWriter;
@property (nonatomic, readonly) PGRectangleDetector *rectangleDetector;

@property (nonatomic, assign) bool alwaysSetFlash;
@property (nonatomic, assign) PGCameraMode currentMode;
@property (nonatomic, assign) PGCameraFlashMode currentFlashMode;
@property (nonatomic, readonly) AVCaptureFlashMode currentDeviceFlashMode;

@property (nonatomic, assign) PGCameraPosition currentCameraPosition;
@property (nonatomic, readonly) PGCameraPosition preferredCameraPosition;

@property (nonatomic, readonly) bool isZoomAvailable;
@property (nonatomic, assign) CGFloat zoomLevel;
@property (nonatomic, readonly) CGFloat minZoomLevel;
@property (nonatomic, readonly) CGFloat maxZoomLevel;

@property (nonatomic, strong) NSArray<NSNumber *> *zoomLevels;

- (void)setZoomLevel:(CGFloat)zoomLevel animated:(bool)animated;

@property (nonatomic, readonly) bool hasUltrawideCamera;
@property (nonatomic, readonly) bool hasTelephotoCamera;

@property (nonatomic, readonly) CGPoint focusPoint;

@property (nonatomic, copy) void(^outputSampleBuffer)(CMSampleBufferRef sampleBuffer, AVCaptureConnection *connection);

@property (nonatomic, copy) bool(^requestPreviewIsMirrored)(void);

@property (nonatomic, copy) void(^crossfadeNeeded)(void);

@property (nonatomic, copy) void(^recognizedQRCode)(NSString *value, AVMetadataMachineReadableCodeObject *object);

- (instancetype)initWithMode:(PGCameraMode)mode position:(PGCameraPosition)position;

- (void)performInitialConfigurationWithCompletion:(void (^)(void))completion;

- (void)setFocusPoint:(CGPoint)point focusMode:(AVCaptureFocusMode)focusMode exposureMode:(AVCaptureExposureMode)exposureMode monitorSubjectAreaChange:(bool)monitorSubjectAreaChange;
- (void)setExposureTargetBias:(CGFloat)bias;

- (bool)isResetNeeded;
- (void)reset;
- (void)resetFlashMode;

- (void)startVideoRecordingWithOrientation:(AVCaptureVideoOrientation)orientation mirrored:(bool)mirrored completion:(void (^)(NSURL *outputURL, CGAffineTransform transform, CGSize dimensions, NSTimeInterval duration, bool success))completion;
- (void)stopVideoRecording;

- (void)captureNextFrameCompletion:(void (^)(UIImage * image))completion;

+ (bool)astroSupportsChatVideoProfile:(PGAstroChatVideoProfile *)profile position:(PGCameraPosition)position NS_SWIFT_NAME(astroSupportsChatVideoProfile(_:position:));
- (void)astroSetChatVideoProfilesForOwner:(NSUUID *)owner front:(PGAstroChatVideoProfile *)front rear:(PGAstroChatVideoProfile *)rear;
- (void)astroClearChatVideoProfilesForOwner:(NSUUID *)owner;

+ (AVCaptureDevice *)_deviceWithCameraPosition:(PGCameraPosition)position;

+ (bool)_isZoomAvailableForDevice:(AVCaptureDevice *)device;

+ (SQueue *)cameraQueue;

@end
