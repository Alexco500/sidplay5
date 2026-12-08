//
//  SPPlaybackSession.h
//  SIDPLAY
//
//  Created by Alexander Coers on 14.11.24.
//

/* SPPlaybackSession is a Objective-C++ wrapper
 * for libsidplayfp. No C++ yaddayadda inside this .h file
 * or this can't be included in regular ObjC classes
 */


#import <Foundation/Foundation.h>

#include "PlaybackSettings.h"


#define USBSIB_PICO_VENDOR_ID      0xCAFE
#define USBSIB_PICO_PRODUCT_ID     0x4011


typedef struct {
    NSUInteger muted;
    NSUInteger solo;
} SPVoiceMix;

static inline BOOL SPVoiceIsMuted(SPVoiceMix mix, NSUInteger voice)
{
    const NSUInteger bit = 1u << voice;
    return (mix.muted & bit) != 0 || (mix.solo != 0 && (mix.solo & bit) == 0);
}

@class PlayerUsbWorker;
@class USBDeviceWatcher;

NS_ASSUME_NONNULL_BEGIN
// for PopupSIDSelector
enum SIDmodelsGUI
{
    M_UNKNOWN = 0,
    M_6581,
    M_8580
};

#define sDefault8580PointCount 31
#define TUNE_BUFFER_SIZE  (65536 + 2 + 0x7c)


@interface SPPlaybackSession : NSObject
@property (nonatomic) BOOL allowsHardwareOutput;
@property (nonatomic, readonly, nullable) NSError *lastError;
@property (nonatomic, strong) PlayerUsbWorker *usbWorker;
@property (nonatomic, strong, nullable) USBDeviceWatcher *usbWatcher;
@property (NS_NONATOMIC_IOSONLY, readonly) const char* sChipModel6581;
@property (NS_NONATOMIC_IOSONLY, readonly) const char* sChipModel8580;
@property (NS_NONATOMIC_IOSONLY, readonly) const char* sChipModelUnknown;
@property (NS_NONATOMIC_IOSONLY, readonly) const char* sChipModelUnspecified;

- (void) setAudioDriver:(void*) audioDriver;
- (void) stopEmuEngine;
- (void) initEmuEngineWithSettings:(struct PlaybackSettings*)settings;
- (void) updateSampleRate:(unsigned int) newSampleRate;
- (BOOL) playTuneByPath:(const char *)filename subtune:(int) subtune withSettings:(struct PlaybackSettings *)settings;
- (BOOL) playTuneFromBuffer:(char *)buffer withLength:(int) length subtune:(int) subtune withSettings:(struct PlaybackSettings *)settings;
- (BOOL) loadTuneByPath:(const char *)filename subtune:(int) subtune withSettings:(struct PlaybackSettings *)settings;
- (BOOL) loadTuneFromBuffer:(char *)buffer withLength:(int) length subtune:(int) subtune withSettings:(struct PlaybackSettings *)settings;
- (BOOL) startPrevSubtune;
- (BOOL) startNextSubtune;
- (BOOL) startSubtune:(int) which;
- (BOOL) initCurrentSubtune;
- (void) fillBufferUSB;
- (void) startPlayback;
- (void) pausePlayback;
- (void) resumePlayback;
- (void) stopPlayback;
- (BOOL) isPlaying;
- (void) fillBuffer:(void*) buffer withLen: (int) len;
- (int) getTempo;       //    { return mCurrentTempo; }
- (void) setTempo:(int)tempo;
@property (nonatomic, readonly) NSUInteger installedSIDCount;
- (uint16_t)sidAddressAtIndex:(NSUInteger)index;
- (nullable NSData *)registersForSIDAtIndex:(NSUInteger)index;
- (SPVoiceMix)voiceMixForSIDAtIndex:(NSUInteger)index;
- (void)setVoiceMix:(SPVoiceMix)mix forSIDAtIndex:(NSUInteger)index;
- (float)volumeForVoice:(NSUInteger)voice forSIDAtIndex:(NSUInteger)index;
- (void)setVoice:(NSUInteger)voice volume:(float)volume forSIDAtIndex:(NSUInteger)index;

//    sid_filter_t*            getFilterSettings()                                    { return &mFilterSettings; }
//    void                    setFilterSettings(sid_filter_t* filterSettings);

- (BOOL) isTuneLoaded; //    { return mSidTune != NULL; }
- (int) getPlaybackSeconds;
- (int) getCurrentSubtune;  //     { return mCurrentSubtune; }
- (int) getSubtuneCount;   //    { return mSubtuneCount; }
- (int) getDefaultSubtune;  // { return mDefaultSubtune; }

- (int) hasTuneInformationStrings;
- (const char*) getCurrentTitle;
- (const char*) getCurrentAuthor;
- (const char*) getCurrentReleaseInfo;
- (unsigned short) getCurrentLoadAddress;
- (unsigned short) getCurrentInitAddress;
- (unsigned short) getCurrentPlayAddress;
- (unsigned short) getSidChips;

- (const char*) getCurrentFormat;
- (int) getCurrentFileSize;
- (char*) getTuneBuffer:(int *) outTuneLength;
- (const char*) getCurrentChipModel;

// for popoverSIDSelector
- (int) getSIDModelFromTune;
- (struct PlaybackSettings*) getCurrentPlaybackSettings;
- (BOOL) isUsbDeviceActive;
- (BOOL) usbError;
- (void)releaseUSBDevices;

- (void)reconnectVendorId:(uint16_t)vid productId:(uint16_t)pid;
- (void)disconnectVendorId:(uint16_t)vid productId:(uint16_t)pid;

@end

NS_ASSUME_NONNULL_END

