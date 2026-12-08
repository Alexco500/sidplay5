//
//  PlayerLibSidplayWrapper.h
//  Created by Alexander Coers on 14.11.24.
//  SPDX-License-Identifier: GPL-2.0-or-later
//

#pragma once

@import Foundation;

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSErrorDomain const SIDPlayerErrorDomain;

typedef NS_ERROR_ENUM(SIDPlayerErrorDomain, SIDPlayerError) {
    SIDPlayerErrorInvalidArgument = 1,
    SIDPlayerErrorInvalidTune,
    SIDPlayerErrorNoTune,
    SIDPlayerErrorEmulation,
    SIDPlayerErrorBackendUnavailable,
    SIDPlayerErrorUnsupportedOperation,
    SIDPlayerErrorDatabase
};

typedef NS_ENUM(NSInteger, SIDBackend) {
    SIDBackendReSIDfp,
    SIDBackendReSID,
    SIDBackendSIDBlaster,
    SIDBackendUSBSIDPico
};

typedef NS_ENUM(NSInteger, SIDChipModel) {
    SIDChipModelUnknown,
    SIDChipModelMOS6581,
    SIDChipModelMOS8580,
    SIDChipModelAny
};

typedef NS_ENUM(NSInteger, SIDTuneClock) {
    SIDTuneClockUnknown,
    SIDTuneClockPAL,
    SIDTuneClockNTSC,
    SIDTuneClockAny
};

typedef NS_ENUM(NSInteger, SIDC64Model) {
    SIDC64ModelPAL,
    SIDC64ModelNTSC,
    SIDC64ModelOldNTSC,
    SIDC64ModelDrean,
    SIDC64ModelPALM
};

typedef NS_ENUM(NSInteger, SIDCIAModel) {
    SIDCIAModelMOS6526,
    SIDCIAModelMOS8521,
    SIDCIAModelMOS6526W4485
};

typedef NS_ENUM(NSInteger, SIDSamplingMethod) {
    SIDSamplingMethodInterpolate,
    SIDSamplingMethodResample,
    SIDSamplingMethodRaw // One sample per chip cycle. Standalone SIDChip only.
};

typedef NS_ENUM(NSInteger, SIDCombinedWaveforms) {
    SIDCombinedWaveformsAverage,
    SIDCombinedWaveformsWeak,
    SIDCombinedWaveformsStrong
};

@interface SIDPlayerConfiguration : NSObject <NSCopying>

@property (nonatomic) SIDBackend backend; // Default reSIDfp
/// First SIDBlaster in serial-number order, or Pico board in USB enumeration order.
@property (nonatomic) NSUInteger hardwareDeviceIndex;
@property (nonatomic) double residFilterBias; // reSID only, -500 to 500 mV
@property (nonatomic) NSUInteger sampleRate; // 8000–192000 Hz, default 48000
@property (nonatomic, getter=isStereo) BOOL stereo; // Default NO
@property (nonatomic) SIDSamplingMethod samplingMethod;
@property (nonatomic) SIDC64Model defaultC64Model;
@property (nonatomic) BOOL forceC64Model;
@property (nonatomic) SIDChipModel defaultSIDModel;
@property (nonatomic) BOOL forceSIDModel;
@property (nonatomic) SIDCIAModel ciaModel;
@property (nonatomic) BOOL digiBoost;
@property (nonatomic) uint16_t powerOnDelay; // 0–8191 cycles, higher values randomize the delay
@property (nonatomic) uint16_t secondSIDAddress; // Fallback if the tune has no second SID address
@property (nonatomic) uint16_t thirdSIDAddress; // Fallback if the tune has no third SID address

@property (nonatomic) SIDCombinedWaveforms combinedWaveforms;
@property (nonatomic) double filter6581Curve; // 0–1
@property (nonatomic) double filter8580Curve; // 0–1
@property (nonatomic) double dacLeakage; // 0–1
@property (nonatomic) double waveformOffset6581; // 0–1
@property (nonatomic) double dcBlockerResistance; // 0–1

@end

/// Immutable metadata for the selected subtune at the time it was read.
@interface SIDTuneMetadata : NSObject

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

@property (nonatomic, readonly, copy) NSString *title;
@property (nonatomic, readonly, copy) NSString *author;
@property (nonatomic, readonly, copy) NSString *releaseInfo;
@property (nonatomic, readonly, copy) NSString *format;
@property (nonatomic, readonly, copy) NSArray<NSString *> *comments;
@property (nonatomic, readonly) NSUInteger fileSize;
@property (nonatomic, readonly) NSUInteger subtuneCount;
@property (nonatomic, readonly) NSUInteger defaultSubtune;
@property (nonatomic, readonly) NSUInteger currentSubtune;
@property (nonatomic, readonly) NSUInteger sidCount;
@property (nonatomic, readonly) uint16_t loadAddress;
@property (nonatomic, readonly) uint16_t initAddress;
@property (nonatomic, readonly) uint16_t playAddress;
@property (nonatomic, readonly) SIDTuneClock clock;

- (uint16_t)addressForSIDAtIndex:(NSUInteger)index;
- (SIDChipModel)modelForSIDAtIndex:(NSUInteger)index;

@end

/// Parses a tune independently of playback. Suitable for library scans and song-length lookups.
@interface SIDTuneDocument : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
- (nullable instancetype)initWithURL:(NSURL *)url error:(NSError **)error;
- (nullable instancetype)initWithData:(NSData *)data error:(NSError **)error;
@property (nonatomic, readonly) SIDTuneMetadata *metadata;
- (BOOL)selectSubtune:(NSUInteger)subtune error:(NSError **)error;
/// Returns 0 if the file has no valid length for this subtune. Subtune zero uses the file's default.
- (NSUInteger)embeddedSongLengthInMillisecondsForSubtune:(NSUInteger)subtune;
- (nullable NSString *)md5UsingLegacyFormat:(BOOL)legacy;
@end

/// HVSC Songlengths.md5 or legacy Songlengths.txt, backed by libsidplayfp SidDatabase.
@interface SIDSongLengthDatabase : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
- (nullable instancetype)initWithURL:(NSURL *)url legacyFormat:(BOOL)legacy error:(NSError **)error;
@property (nonatomic, readonly, copy) NSURL *URL;
@property (nonatomic, readonly) BOOL legacyFormat;
/// Returns -1 when unavailable. Subtune zero uses the document's default song.
- (NSInteger)lengthInMillisecondsForDocument:(SIDTuneDocument *)document
                                   subtune:(NSUInteger)subtune error:(NSError **)error;
/// Subtunes are 1-based. Supply the hash appropriate to the database format.
- (NSInteger)lengthInMillisecondsForMD5:(NSString *)md5 subtune:(NSUInteger)subtune error:(NSError **)error;
@end

/// STILView access to DOCUMENTS/STIL.txt and optional BUGlist.txt below an HVSC root.
@interface SIDSTILDatabase : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
- (nullable instancetype)initWithHVSCURL:(NSURL *)root error:(NSError **)error;
@property (nonatomic, readonly) float databaseVersion;
/// Paths are relative to HVSC, starting with /. Subtune zero returns the entire entry.
- (nullable NSString *)entryForRelativePath:(NSString *)path subtune:(NSUInteger)subtune;
- (nullable NSString *)globalCommentForRelativePath:(NSString *)path;
- (nullable NSString *)bugForRelativePath:(NSString *)path subtune:(NSUInteger)subtune;
/// Builds the text index needed by a browser's full-text search. Call on a background worker.
- (nullable NSDictionary<NSString *, NSString *> *)allEntriesWithError:(NSError **)error;
@end

/// Software playback of SID tunes. Serialize calls on each instance.
@interface PlayerLibSidplayWrapper : NSObject

@property (class, nonatomic, readonly, copy) NSString *libraryVersion;
@property (nonatomic, readonly, copy) SIDPlayerConfiguration *configuration;
@property (nonatomic, readonly, nullable) SIDTuneMetadata *tuneMetadata;
@property (nonatomic, readonly, getter=isTuneLoaded) BOOL tuneLoaded;
@property (nonatomic, readonly, getter=isPlaying) BOOL playing;
@property (nonatomic, readonly) NSUInteger channelCount;
@property (nonatomic, readonly) NSUInteger installedSIDCount;
/// Position in the tune in seconds. Advances faster while fast-forwarding.
@property (nonatomic, readonly) NSTimeInterval playbackTime;
@property (nonatomic, readonly) uint16_t cia1TimerA;
@property (nonatomic, readonly, getter=isHardwareOutput) BOOL hardwareOutput;

/// Applies a copy. On success, a loaded subtune restarts with its prior play/pause state.
/// Reconfiguring an active hardware session closes it first. A failed replacement leaves it stopped.
- (BOOL)applyConfiguration:(SIDPlayerConfiguration *)configuration error:(NSError **)error
    NS_SWIFT_NAME(apply(_:));

/// Each non-nil image must be exactly 8192 bytes (KERNAL/BASIC) or 4096 bytes (character).
/// Call before loading a tune that requires ROMs. A loaded subtune restarts on success.
- (BOOL)setKernalROM:(nullable NSData *)kernal
           basicROM:(nullable NSData *)basic
       characterROM:(nullable NSData *)character
              error:(NSError **)error;

/// Subtunes are 1-based. Pass zero to select the tune's default. Loading leaves playback paused.
/// Use a file URL for formats with companion files, such as MUS/STR.
- (BOOL)loadTuneAtURL:(NSURL *)url subtune:(NSUInteger)subtune error:(NSError **)error
    NS_SWIFT_NAME(loadTune(at:subtune:));
- (BOOL)loadTuneData:(NSData *)data subtune:(NSUInteger)subtune error:(NSError **)error
    NS_SWIFT_NAME(loadTune(data:subtune:));
- (BOOL)selectSubtune:(NSUInteger)subtune error:(NSError **)error;
- (void)unloadTune;

- (void)startPlayback;
- (void)pausePlayback;
- (void)resumePlayback;
/// Rewinds the current subtune and leaves it paused.
- (BOOL)stopPlaybackWithError:(NSError **)error NS_SWIFT_NAME(stopPlayback());

/// Drives USB output synchronously, including real-time pacing, on the caller's worker thread.
/// 1–20000 C64 cycles per call. Call repeatedly after startPlayback. Paused calls do no work.
- (BOOL)runHardwareForCycles:(uint32_t)cycles error:(NSError **)error;

/// 1 is normal playback. Whole-number multipliers from 2 through 20 fast-forward software output.
/// Applies to the next render call and is retained when rewinding or loading another tune.
@property (nonatomic, readonly) NSUInteger fastForwardMultiplier; // Rounded if playbackRate is fractional.
- (BOOL)setFastForwardMultiplier:(NSUInteger)multiplier error:(NSError **)error
    NS_SWIFT_NAME(setFastForward(_:));
/// Continuous software playback rate from 0.5 through 20. Hardware output uses 1.
@property (nonatomic, readonly) double playbackRate;
- (BOOL)setPlaybackRate:(double)rate error:(NSError **)error NS_SWIFT_NAME(setPlaybackRate(_:));

/// Interleaved signed 16-bit PCM. Provide room for frameCount * channelCount samples.
/// Returns frames rendered. The rest is zeroed when paused, unloaded or after an error.
/// An emulation error stops playback. The return value still counts any frames already written.
- (NSUInteger)renderIntoBuffer:(int16_t *)buffer
                         frames:(NSUInteger)frameCount
                          error:(NSError **)error NS_SWIFT_NAME(render(into:frames:error:));

/// SID indices are 0-based. Voices 0–2 are oscillators, voice 3 is volume-register digis.
/// Software oscillator mutes silence the voice at its output and preserve its configured volume.
/// Hardware and digi mutes affect subsequent SID register writes.
- (BOOL)setVoice:(NSUInteger)voice muted:(BOOL)muted forSIDAtIndex:(NSUInteger)index;
/// Filter switches affect subsequent SID register writes.
- (BOOL)setFilterEnabled:(BOOL)enabled forSIDAtIndex:(NSUInteger)index;
/// Software output only. Volume is a linear gain from 0 to 1 for voices 0–2 on the selected SID.
- (BOOL)setVoice:(NSUInteger)voice volume:(float)volume forSIDAtIndex:(NSUInteger)index;
/// Returns the configured software volume, or 0 if the indices are out of range.
- (float)volumeForVoice:(NSUInteger)voice forSIDAtIndex:(NSUInteger)index;
- (nullable NSData *)registersForSIDAtIndex:(NSUInteger)index; // 32-byte copy
- (SIDChipModel)emulatedModelForSIDAtIndex:(NSUInteger)index;
- (nullable NSString *)tuneMD5UsingLegacyFormat:(BOOL)legacy;

@end

/// An in-memory snapshot from this framework build.
@interface SIDChipState : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@end

/// Common register and timing interface for one SID chip. Serialize calls on each instance.
/// Hardware adapters translate cycle delays and writes into their device's command stream.
@protocol SIDDevice <NSObject>

@property (nonatomic, readonly, copy) NSString *backendIdentifier;
@property (nonatomic, readonly, copy) NSString *backendName;
@property (nonatomic, readonly, copy) NSString *backendVersion;

- (void)reset;
- (void)writeRegister:(uint8_t)address value:(uint8_t)value;
/// Advances the chip timeline by exactly cycles. Software emulates the full analog stage.
/// PCM generated during this interval is discarded. Hardware adapters preserve command ordering.
- (void)advanceCycles:(uint32_t)cycles;

@optional
/// Implement only if register reads are supported by the backend.
- (uint8_t)readRegister:(uint8_t)address;

@end

/// A software SID backend that generates mono signed 16-bit PCM.
@protocol SIDAudioDevice <SIDDevice>

@property (nonatomic, readonly) double clockFrequency;
@property (nonatomic, readonly) double sampleRate;

/// Provide room for frameCount samples. Returns the number of chip cycles run.
- (uint64_t)renderIntoBuffer:(int16_t *)buffer frames:(NSUInteger)frameCount
    NS_SWIFT_NAME(render(into:frames:));
/// Provide room for cycles samples. Returns the number of samples written.
- (NSUInteger)clockCycles:(uint32_t)cycles intoBuffer:(int16_t *)buffer;

@end

/// Standalone reSIDfp implementation of SIDAudioDevice. Serialize calls on each instance.
/// Backend-specific filter controls and snapshots are exposed by this concrete class.
@interface SIDChip : NSObject <SIDAudioDevice>

@property (class, nonatomic, readonly, copy) NSString *libraryVersion;
@property (nonatomic, readonly, copy) NSString *backendIdentifier;
@property (nonatomic, readonly, copy) NSString *backendName;
@property (nonatomic, readonly, copy) NSString *backendVersion;
@property (nonatomic, readonly) SIDChipModel model;
@property (nonatomic, readonly) double clockFrequency;
@property (nonatomic, readonly) double sampleRate;
@property (nonatomic, readonly) SIDSamplingMethod samplingMethod;

- (BOOL)setChipModel:(SIDChipModel)model error:(NSError **)error;
/// Clock range 900 kHz–1.1 MHz. Sample rate 8–192 kHz for interpolation or resampling.
- (BOOL)configureClockFrequency:(double)clockFrequency
                     sampleRate:(double)sampleRate
                         method:(SIDSamplingMethod)method
                          error:(NSError **)error;

- (void)reset;
- (void)advanceCycles:(uint32_t)cycles;
- (void)writeRegister:(uint8_t)address value:(uint8_t)value;
- (uint8_t)readRegister:(uint8_t)address;
- (uint8_t)peekRegister:(uint8_t)address;
- (void)setExternalInput:(int16_t)value;
- (void)setPaddleX:(uint8_t)x y:(uint8_t)y;
- (BOOL)setCombinedWaveforms:(SIDCombinedWaveforms)strength;
- (void)setFilterEnabled:(BOOL)enabled;
- (void)setFilter6581Curve:(double)curve;
- (void)setFilter8580Curve:(double)curve;
- (void)setDACLeakage:(double)level;
- (void)setWaveformOffset6581:(double)offset;
- (void)setDCBlockerResistance:(double)resistance;

/// The current libresidfp uses shared 6581 filter parameters for all chips and players.
+ (BOOL)setShared6581FilterRange:(double)range oldCapacitors:(BOOL)oldCapacitors;

/// Renders frameCount mono PCM samples and returns the number of chip cycles run.
- (uint64_t)renderIntoBuffer:(int16_t *)buffer frames:(NSUInteger)frameCount
    NS_SWIFT_NAME(render(into:frames:));
/// Runs exactly cycles chip cycles. Provide space for cycles samples. Returns samples written.
- (NSUInteger)clockCycles:(uint32_t)cycles intoBuffer:(int16_t *)buffer;
/// Runs the digital circuitry only. Reset before switching back to audio generation.
- (void)clockDigitalCycles:(uint32_t)cycles;
/// Runs only the circuitry needed to read OSC3/ENV3. Reset before generating audio again.
- (void)clockSilentCycles:(uint32_t)cycles;

- (SIDChipState *)saveState;
- (void)restoreState:(SIDChipState *)state;

@end

/// Standalone legacy reSID software emulation.
@interface SIDReSIDChip : NSObject <SIDAudioDevice>
@property (class, nonatomic, readonly, copy) NSString *libraryVersion;
@property (nonatomic, readonly, copy) NSString *backendIdentifier;
@property (nonatomic, readonly, copy) NSString *backendName;
@property (nonatomic, readonly, copy) NSString *backendVersion;
@property (nonatomic, readonly) double clockFrequency;
@property (nonatomic, readonly) double sampleRate;
@property (nonatomic, readonly) SIDChipModel model;
- (BOOL)setChipModel:(SIDChipModel)model error:(NSError **)error;
- (BOOL)configureClockFrequency:(double)clockFrequency sampleRate:(double)sampleRate
                        method:(SIDSamplingMethod)method error:(NSError **)error;
- (void)reset;
- (void)writeRegister:(uint8_t)address value:(uint8_t)value;
- (uint8_t)readRegister:(uint8_t)address;
- (void)advanceCycles:(uint32_t)cycles;
- (uint64_t)renderIntoBuffer:(int16_t *)buffer frames:(NSUInteger)frameCount
    NS_SWIFT_NAME(render(into:frames:));
- (NSUInteger)clockCycles:(uint32_t)cycles intoBuffer:(int16_t *)buffer;
- (void)setFilterEnabled:(BOOL)enabled;
- (BOOL)setFilterBias:(double)millivolts;
@end

/// Direct hardware access. Each object exclusively owns its selected device.
@interface SIDHardwareDevice : NSObject <SIDDevice>
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
/// Returns the USB component version without opening a device. Software backends return nil.
+ (nullable NSString *)versionForBackend:(SIDBackend)backend NS_SWIFT_NAME(version(for:));
/// Opens one SIDBlaster, or a Pico board with access to chip indices 0 through sidIndex.
- (nullable instancetype)initWithBackend:(SIDBackend)backend
                             deviceIndex:(NSUInteger)deviceIndex
                                sidIndex:(NSUInteger)sidIndex
                                   error:(NSError **)error NS_DESIGNATED_INITIALIZER;
@property (nonatomic, readonly, copy) NSString *backendIdentifier;
@property (nonatomic, readonly, copy) NSString *backendName;
/// Component version for this backend. USBSID-Pico reports the upstream driver version.
@property (nonatomic, readonly, copy) NSString *backendVersion;
@property (nonatomic, readonly, nullable) NSError *lastError;
- (void)reset;
- (void)writeRegister:(uint8_t)address value:(uint8_t)value;
- (uint8_t)readRegister:(uint8_t)address;
- (void)advanceCycles:(uint32_t)cycles;
/// Sends pending commands and waits until the requested hardware time.
- (BOOL)flushWithError:(NSError **)error;
- (BOOL)setClockFrequency:(double)frequency error:(NSError **)error;
@end

NS_ASSUME_NONNULL_END
