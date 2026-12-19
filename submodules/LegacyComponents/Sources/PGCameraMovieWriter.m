#import <LegacyComponents/PGCameraMovieWriter.h>

#import "LegacyComponentsInternal.h"

#import <SSignalKit/SSignalKit.h>
#import <LegacyComponents/TGPhotoEditorUtils.h>

#import <AVFoundation/AVFoundation.h>

@interface PGCameraMovieWriter ()
{
    AVAssetWriter *_assetWriter;
    AVAssetWriterInput *_videoInput;
    AVAssetWriterInput *_audioInput;

    bool _startedWriting;
    bool _finishedWriting;
    
    CGAffineTransform _videoTransform;
    NSDictionary *_videoOutputSettings;
    NSDictionary *_audioOutputSettings;
    
    CMTime _startTimeStamp;
    CMTime _lastVideoTimeStamp;
    CMTime _lastAudioTimeStamp;
    
    NSMutableArray *_delayedAudioSamples;
    
    NSTimeInterval _captureStartTime;
    SQueue *_queue;
    
    bool _stopIminent;
    bool _astroTerminalSent;
    bool _astroFinalizationStarted;
    bool _astroHasWrittenVideo;
    void (^_finishCompletion)(void);
}
@end

@implementation PGCameraMovieWriter

- (instancetype)initWithVideoTransform:(CGAffineTransform)videoTransform videoOutputSettings:(NSDictionary *)videoSettings audioOutputSettings:(NSDictionary *)audioSettings
{
    self = [super init];
    if (self != nil)
    {
        _videoTransform = videoTransform;
        _videoOutputSettings = videoSettings;
        _audioOutputSettings = audioSettings;
        
        _queue = [[SQueue alloc] init];
        
        _delayedAudioSamples = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)_astroNotifyStartupFailure
{
    void (^failed)(void) = self.astroStartupFailed;
    if (failed != nil && !_astroTerminalSent) {
        _astroTerminalSent = true;
        TGDispatchOnMainThread(failed);
    }
}

- (void)startRecording
{
    [_queue dispatch:^
    {
        if (_isRecording || _finishedWriting)
            return;
        
        _captureStartTime = CFAbsoluteTimeGetCurrent();
        
        NSError *error = nil;
        
        NSString *path = [PGCameraMovieWriter tempOutputPath];
        
        if ([[NSFileManager defaultManager] fileExistsAtPath:path])
            [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
        
        _assetWriter = [[AVAssetWriter alloc] initWithURL:[NSURL fileURLWithPath:path] fileType:[PGCameraMovieWriter outputFileType] error:&error];

        if (_assetWriter == nil && (error != nil || self.astroStartupFailed != nil))
        {
            TGLegacyLog(@"ERROR: camera movie writer failed to initialize: %@", error);
            [self _astroNotifyStartupFailure];
            return;
        }
        if (self.astroStartupFailed != nil
            && ![_assetWriter canApplyOutputSettings:_videoOutputSettings forMediaType:AVMediaTypeVideo]) {
            [self _astroNotifyStartupFailure];
            return;
        }

        _videoInput = [[AVAssetWriterInput alloc] initWithMediaType:AVMediaTypeVideo outputSettings:_videoOutputSettings];
        _videoInput.expectsMediaDataInRealTime = true;
        _videoInput.transform = _videoTransform;
        
        if ([_assetWriter canAddInput:_videoInput])
        {
            [_assetWriter addInput:_videoInput];
        }
        else
        {
            TGLegacyLog(@"ERROR: camera movie writer failed to add video input");
            [self _astroNotifyStartupFailure];
            return;
        }
        
        if (_audioOutputSettings != nil)
        {
            _audioInput = [[AVAssetWriterInput alloc] initWithMediaType:AVMediaTypeAudio outputSettings:_audioOutputSettings];
            _audioInput.expectsMediaDataInRealTime = true;
            if ([_assetWriter canAddInput:_audioInput])
            {
                [_assetWriter addInput:_audioInput];
            }
            else
            {
                TGLegacyLog(@"ERROR: camera movie writer failed to add audio input");
                [self _astroNotifyStartupFailure];
                return;
            }
        }
        
        BOOL writing = [_assetWriter startWriting];
        if (!writing && self.astroStartupFailed != nil) {
            [self _astroNotifyStartupFailure];
            return;
        }
        _isRecording = true;
    }];
}

- (void)_astroReleaseDelayedAudio
{
    for (id sample in _delayedAudioSamples)
        CFRelease((__bridge CMSampleBufferRef)sample);
    _delayedAudioSamples = nil;
}

- (void)astroCancelOwnedClip
{
    [_queue dispatch:^{
        if (self.astroStartupFailed == nil || _astroFinalizationStarted)
            return; // the capture session rejects the result once in-progress finalization returns
        _isRecording = false;
        _stopIminent = true;
        if (_assetWriter.status == AVAssetWriterStatusWriting)
            [_assetWriter cancelWriting];
        [self _astroReleaseDelayedAudio];
        [self _astroNotifyStartupFailure];
    }];
}

- (void)stopRecordingWithCompletion:(void (^)(void))completion
{
    [_queue dispatch:^
    {
        const CFTimeInterval elapsed = fabs(CFAbsoluteTimeGetCurrent() - _captureStartTime);
        if (elapsed < 0.5) {
            if (self.astroStartupFailed != nil && _isRecording) {
                // A custom-format clip can be stopped while its writer is still
                // being created; preserve the minimum duration without losing stop.
                TGDispatchAfter(0.55 - elapsed, _queue._dispatch_queue, ^{
                    if (_isRecording && !_stopIminent)
                        [self stopRecordingWithCompletion:completion];
                });
            }
            return;
        }
        
        _stopIminent = true;
        _finishCompletion = completion;

        if (self.astroStartupFailed != nil) {
            if (_assetWriter.status != AVAssetWriterStatusWriting || !_astroHasWrittenVideo) {
                [self astroCancelOwnedClip];
            } else if (_audioOutputSettings == nil || !CMTIME_IS_VALID(_lastAudioTimeStamp)
                       || CMTimeCompare(_lastVideoTimeStamp, _lastAudioTimeStamp) >= 0) {
                [self _finishWithCompletion];
            } else {
                // Give video a short chance to catch up with audio, but never
                // wait indefinitely for a new frame to end this capture.
                TGDispatchAfter(0.25, _queue._dispatch_queue, ^{
                    if (_isRecording && _stopIminent)
                        [self _finishWithCompletion];
                });
            }
            return;
        }

        if (_assetWriter.status == AVAssetWriterStatusUnknown || _assetWriter.status > AVAssetWriterStatusCompleted)
        {
            TGDispatchOnMainThread(^
            {
                if (self.finishedWithMovieAtURL != nil)
                    self.finishedWithMovieAtURL(nil, CGAffineTransformIdentity, CGSizeZero, 0.0, false);
                TGLegacyLog(@"ERROR: camera movie writer failed to write movie: %@", _assetWriter.error);
                
                _assetWriter = nil;
            });
            
            return;
        }
        
        if (_audioOutputSettings == nil)
            [self _finishWithCompletion];
    }];
}

- (void)_finishWithCompletion
{
    if (self.astroStartupFailed != nil) {
        if (_astroFinalizationStarted)
            return;
        _astroFinalizationStarted = true;
        [self _astroReleaseDelayedAudio];
    }
    _isRecording = false;
    
    __weak PGCameraMovieWriter *weakSelf = self;
    [_assetWriter finishWritingWithCompletionHandler:^
    {
        __strong PGCameraMovieWriter *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        
        strongSelf->_finishedWriting = true;
        
        TGDispatchOnMainThread(^
        {
            if (strongSelf->_assetWriter.status == AVAssetWriterStatusCompleted)
            {
                if (strongSelf.finishedWithMovieAtURL != nil)
                {
                    AVURLAsset *asset = [[AVURLAsset alloc] initWithURL:strongSelf->_assetWriter.outputURL options:nil];
                    AVAssetTrack *track = [[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];
                    CGSize dimensions = TGTransformDimensionsWithTransform(track.naturalSize, strongSelf->_videoTransform);
                    strongSelf.finishedWithMovieAtURL(strongSelf->_assetWriter.outputURL, strongSelf->_videoTransform, dimensions, strongSelf.currentDuration, true);
                }
            }
            else
            {
                if (strongSelf.finishedWithMovieAtURL != nil)
                    strongSelf.finishedWithMovieAtURL(strongSelf->_assetWriter.outputURL, CGAffineTransformIdentity, CGSizeZero, 0.0, false);
                TGLegacyLog(@"ERROR: camera movie writer failed to write movie: %@", strongSelf->_assetWriter.error);
            }
            
            strongSelf->_assetWriter = nil;
            
            if (_finishCompletion != nil)
                _finishCompletion();
        });
    }];

}

- (void)_processSampleBuffer:(CMSampleBufferRef)sampleBuffer
{
    CFRetain(sampleBuffer);
    [_queue dispatch:^
    {
        const bool astroOwned = self.astroStartupFailed != nil;
        if (astroOwned && !_isRecording) {
            CFRelease(sampleBuffer);
            return;
        }
        CMFormatDescriptionRef formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer);
        CMMediaType mediaType = CMFormatDescriptionGetMediaType(formatDescription);
        CMTime timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
        
        if (_assetWriter.status > AVAssetWriterStatusCompleted)
        {
            TGLegacyLog(@"WARNING: camera movie writer status is %d", _assetWriter.status);
            if (_assetWriter.status == AVAssetWriterStatusFailed)
            {
                TGLegacyLog(@"ERROR: camera movie writer error: %@", _assetWriter.error);
                _isRecording = false;
                
                if (self.finishedWithMovieAtURL != nil)
                    self.finishedWithMovieAtURL(_assetWriter.outputURL, CGAffineTransformIdentity, CGSizeZero, 0.0, false);
            }
            if (astroOwned) {
                [self _astroReleaseDelayedAudio];
                CFRelease(sampleBuffer);
            }
            return;
        }

        bool keepSample = false;
        if (mediaType == kCMMediaType_Video)
        {
            if (!_startedWriting)
            {
                [_assetWriter startSessionAtSourceTime:timestamp];
                _startTimeStamp = timestamp;

                _startedWriting = true;
            }
            
            if (astroOwned && !_videoInput.readyForMoreMediaData) {
                CFRelease(sampleBuffer);
                return;
            }
            while (!astroOwned && !_videoInput.readyForMoreMediaData)
            {
                NSDate *maxDate = [NSDate dateWithTimeIntervalSinceNow:0.1];
                [[NSRunLoop currentRunLoop] runUntilDate:maxDate];
            }

            bool success = [_videoInput appendSampleBuffer:sampleBuffer];
            if (success) {
                _lastVideoTimeStamp = timestamp;
                _astroHasWrittenVideo = astroOwned;
            } else
                TGLegacyLog(@"ERROR: camera movie writer failed to append pixel buffer");
            
            if (_audioOutputSettings != nil && _stopIminent && CMTimeCompare(_lastVideoTimeStamp, _lastAudioTimeStamp) != -1) {
                [self _finishWithCompletion];
            }
        }
        else if (mediaType == kCMMediaType_Audio && !_stopIminent)
        {
            if (!_startedWriting)
            {
                if (!astroOwned || _delayedAudioSamples.count < 60) {
                    [_delayedAudioSamples addObject:(__bridge id _Nonnull)(sampleBuffer)];
                    keepSample = true;
                }
            }
            else
            {
                if (_delayedAudioSamples.count > 0)
                {
                    for (id sample in _delayedAudioSamples)
                    {
                        CMSampleBufferRef buffer = (__bridge CMSampleBufferRef)(sample);
                        if (!astroOwned || _audioInput.readyForMoreMediaData)
                            [_audioInput appendSampleBuffer:buffer];
                        CFRelease(buffer);
                    }
                    
                    _delayedAudioSamples = nil;
                }
                
                if (astroOwned && !_audioInput.readyForMoreMediaData) {
                    CFRelease(sampleBuffer);
                    return;
                }
                while (!astroOwned && !_audioInput.isReadyForMoreMediaData)
                {
                    NSDate *maxDate = [NSDate dateWithTimeIntervalSinceNow:0.1];
                    [[NSRunLoop currentRunLoop] runUntilDate:maxDate];
                }
            
                bool success = [_audioInput appendSampleBuffer:sampleBuffer];
                if (success)
                    _lastAudioTimeStamp = timestamp;
                else
                    TGLegacyLog(@"ERROR: camera movie writer failed to append audio buffer");
            }
        }
        
        if (!keepSample)
            CFRelease(sampleBuffer);
    }];
}

- (NSTimeInterval)currentDuration
{
    return CMTimeGetSeconds(CMTimeSubtract(_lastVideoTimeStamp, _startTimeStamp));
}

+ (NSString *)outputFileType
{
    return AVFileTypeMPEG4;
}

+ (NSString *)tempOutputPath
{
    return [NSTemporaryDirectory() stringByAppendingPathComponent:[[NSString alloc] initWithFormat:@"camvideo_%x.mp4", (int)arc4random()]];
}

@end
