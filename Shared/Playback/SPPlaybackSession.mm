// App playback coordination using SIDPlayer.framework.
// SPDX-License-Identifier: GPL-2.0-or-later
#import "SPPlaybackSession.h"
#import "PlayerUsbWorker.h"
#import "USBDeviceWatcher.h"
@import SIDPlayer;
#include "AudioCoreDriverNew.h"
#include "ROMs/k.h"
#include "ROMs/b.h"
#include "ROMs/c.h"
#include <algorithm>
#include <vector>
#include <cmath>

static NSString *SPPlaybackBackendName(SIDBackend backend)
{
    switch (backend) {
        case SIDBackendReSIDfp: return @"reSIDfp";
        case SIDBackendReSID: return @"reSID";
        case SIDBackendSIDBlaster: return @"SIDBlaster";
        case SIDBackendUSBSIDPico: return @"USBSID-Pico";
    }
    return @"Unknown backend";
}

@implementation SPPlaybackSession {
    BOOL _allowsHardwareOutput;
    PlayerLibSidplayWrapper *_engine;
    AudioCoreDriverNew *_audioDriver;
    PlaybackSettings _settings;
    SIDTuneMetadata *_metadata;
    NSMutableData *_data;
    NSError *_lastError;
    std::vector<SPVoiceMix> _voiceMixes;
    std::vector<int16_t> _oversampled;
    NSUInteger _oversampling;
    int _tempo;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _engine = [PlayerLibSidplayWrapper new];
        _tempo = 50;
        _oversampling = 1;
        _settings.mFrequency = 48000;
        _settings.mOversampling = 1;
        [_engine setKernalROM:[NSData dataWithBytes:kernalr length:sizeof(kernalr)]
                     basicROM:[NSData dataWithBytes:basicr length:sizeof(basicr)]
                 characterROM:[NSData dataWithBytes:charr length:sizeof(charr)] error:NULL];
        _usbWorker = [PlayerUsbWorker new];
        __weak SPPlaybackSession *weakSelf = self;
        _usbWorker.iterationBlock = ^{ [weakSelf fillBufferUSB]; };
    }
    return self;
}

- (void)dealloc
{
    [_usbWorker stop];
}

@synthesize allowsHardwareOutput = _allowsHardwareOutput;

- (void)setAllowsHardwareOutput:(BOOL)allowed
{
    _allowsHardwareOutput = allowed;
    if (!allowed) { self.usbWatcher = nil; return; }
    __weak SPPlaybackSession *weakSelf = self;
    Class watcher = NSClassFromString(@"USBDeviceWatcher");
    self.usbWatcher = [[watcher alloc] initWithDevices:@[
        @{@"vid": @0xcafe, @"pid": @0x4011},
        @{@"vid": @0x1234, @"pid": @0x0002}
    ] handler:^(USBDeviceEvent event, uint16_t vendor, uint16_t product) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (event == USBDeviceEventDetached) [weakSelf disconnectVendorId:vendor productId:product];
            else [weakSelf reconnectVendorId:vendor productId:product];
        });
    }];
}

- (NSError *)lastError { @synchronized(self) { return _lastError; } }
- (const char *)sChipModel6581 { return "MOS 6581"; }
- (const char *)sChipModel8580 { return "MOS 8580"; }
- (const char *)sChipModelUnknown { return "Unknown"; }
- (const char *)sChipModelUnspecified { return "Unspecified"; }
- (void)setAudioDriver:(void *)driver { _audioDriver = static_cast<AudioCoreDriverNew *>(driver); }

- (SIDPlayerConfiguration *)configurationForSettings:(const PlaybackSettings *)settings
{
    SIDPlayerConfiguration *configuration = [SIDPlayerConfiguration new];
    int sampleRate = settings->mFrequency > 0 ? settings->mFrequency : 48000;
    _oversampling = std::max(1, settings->mOversampling);
    _oversampling = std::min<NSUInteger>(_oversampling, std::max(1, 192000 / sampleRate));
    configuration.sampleRate = sampleRate * _oversampling;
    configuration.stereo = NO; // Existing app audio and export paths consume mono Int16 samples.
    configuration.defaultC64Model = settings->mClockSpeed == 0 ? SIDC64ModelPAL : SIDC64ModelNTSC;
    configuration.forceC64Model = settings->mForceSidModel;
    configuration.forceSIDModel = settings->mForceSidModel || settings->SIDselectorOverrideActive;
    int model = settings->SIDselectorOverrideActive ? settings->SIDselectorOverrideModel : settings->mSidModel;
    configuration.defaultSIDModel = model == 0 ? SIDChipModelMOS6581 : SIDChipModelMOS8580;
    // Zero selects automatic USB detection for the main app. Export and preview use software.
    NSInteger selected = [[NSUserDefaults standardUserDefaults] integerForKey:@"SPPlaybackBackend"];
    if (selected == 2) configuration.backend = SIDBackendReSID;
    if (self.allowsHardwareOutput && selected == 3) configuration.backend = SIDBackendSIDBlaster;
    if (self.allowsHardwareOutput && selected == 4) configuration.backend = SIDBackendUSBSIDPico;
    return configuration;
}

- (void)initEmuEngineWithSettings:(PlaybackSettings *)settings
{
    if (!settings) return;
    BOOL playing = self.isPlaying;
    [self pausePlayback];
    @synchronized(self) {
        _settings = *settings;
        SIDPlayerConfiguration *configuration = [self configurationForSettings:settings];
        NSError *error = nil;
        [_engine applyConfiguration:configuration error:&error];
        _lastError = error;
        _metadata = _engine.tuneMetadata;
    }
    if (playing && !_lastError) [self resumePlayback];
}

- (void)updateSampleRate:(unsigned int)rate
{
    PlaybackSettings settings = _settings;
    settings.mFrequency = rate;
    [self initEmuEngineWithSettings:&settings];
}

- (BOOL)loadData:(NSData *)data URL:(NSURL *)url subtune:(int)subtune settings:(PlaybackSettings *)settings
{
    [self stopPlayback];
    @synchronized(self) {
        _settings = *settings;
        SIDPlayerConfiguration *configuration = [self configurationForSettings:settings];
        const BOOL automatic = self.allowsHardwareOutput &&
            [[NSUserDefaults standardUserDefaults] integerForKey:@"SPPlaybackBackend"] == 0;
        // applyConfiguration: restarts the loaded tune. After software fallback,
        // load the new tune in software before testing its USB requirements.
        const BOOL tryHardwareAfterLoad = automatic && _engine.isTuneLoaded && !_engine.isHardwareOutput;
        NSArray<NSNumber *> *hardware = @[@(SIDBackendUSBSIDPico), @(SIDBackendSIDBlaster)];
        NSArray<NSNumber *> *backends = @[@(configuration.backend)];
        if (automatic && !tryHardwareAfterLoad) {
            backends = [hardware arrayByAddingObject:@(SIDBackendReSIDfp)];
        }
        BOOL loaded = NO;
        for (NSNumber *backend in backends) {
            NSError *error = nil;
            configuration.backend = (SIDBackend)backend.integerValue;
            if (![_engine applyConfiguration:configuration error:&error]) {
                _lastError = error;
                NSLog(@"SIDPLAY: %@ configuration failed: %@", SPPlaybackBackendName(configuration.backend), error.localizedDescription);
                continue;
            }
            loaded = url ? [_engine loadTuneAtURL:url subtune:std::max(0, subtune) error:&error]
                         : [_engine loadTuneData:data subtune:std::max(0, subtune) error:&error];
            _lastError = error;
            if (loaded) break;
            NSLog(@"SIDPLAY: %@ tune load failed: %@", SPPlaybackBackendName(configuration.backend), error.localizedDescription);
        }
        if (!loaded) {
            NSLog(@"SID playback load failed: %@", _lastError.localizedDescription);
            return NO;
        }
        _tempo = 50;
        [_engine setFastForwardMultiplier:1 error:NULL];
        if (tryHardwareAfterLoad) {
            // A failed hardware configuration leaves the software session intact.
            for (NSNumber *backend in hardware) {
                NSError *error = nil;
                configuration.backend = (SIDBackend)backend.integerValue;
                if ([_engine applyConfiguration:configuration error:&error]) break;
                NSLog(@"SIDPLAY: %@ configuration failed: %@", SPPlaybackBackendName(configuration.backend), error.localizedDescription);
            }
        }
        _data = [data mutableCopy];
        _metadata = _engine.tuneMetadata;
        return YES;
    }
}

- (BOOL)loadTuneByPath:(const char *)path subtune:(int)subtune withSettings:(PlaybackSettings *)settings
{
    if (!path || !settings) return NO;
    NSURL *url = [NSURL fileURLWithFileSystemRepresentation:path isDirectory:NO relativeToURL:nil];
    NSData *data = [NSData dataWithContentsOfURL:url];
    return [self loadData:data URL:url subtune:subtune settings:settings];
}

- (BOOL)loadTuneFromBuffer:(char *)buffer withLength:(int)length subtune:(int)subtune withSettings:(PlaybackSettings *)settings
{
    if (!buffer || length <= 0 || !settings) return NO;
    return [self loadData:[NSData dataWithBytes:buffer length:length] URL:nil subtune:subtune settings:settings];
}

- (BOOL)playTuneByPath:(const char *)path subtune:(int)subtune withSettings:(PlaybackSettings *)settings
{
    BOOL loaded = [self loadTuneByPath:path subtune:subtune withSettings:settings];
    if (loaded) [self startPlayback];
    return loaded;
}

- (BOOL)playTuneFromBuffer:(char *)buffer withLength:(int)length subtune:(int)subtune withSettings:(PlaybackSettings *)settings
{
    BOOL loaded = [self loadTuneFromBuffer:buffer withLength:length subtune:subtune withSettings:settings];
    if (loaded) [self startPlayback];
    return loaded;
}

- (BOOL)startSubtune:(int)subtune
{
    BOOL playing = self.isPlaying;
    [self pausePlayback];
    BOOL selected;
    @synchronized(self) {
        NSError *error = nil;
        selected = [_engine selectSubtune:std::max(0, subtune) error:&error];
        _lastError = error;
        _metadata = _engine.tuneMetadata;
    }
    if (selected && playing) [self startPlayback];
    return selected;
}
- (BOOL)startPrevSubtune { return [self startSubtune:std::max(1, [self getCurrentSubtune] - 1)]; }
- (BOOL)startNextSubtune { return [self startSubtune:std::min([self getSubtuneCount], [self getCurrentSubtune] + 1)]; }
- (BOOL)initCurrentSubtune { return [self startSubtune:[self getCurrentSubtune]]; }

- (void)startPlayback
{
    @synchronized(self) { [_engine startPlayback]; }
    if (self.isUsbDeviceActive) {
        [_usbWorker start];
        [_usbWorker resume];
    } else if (_audioDriver) {
        _audioDriver->startPlayback();
    }
}
- (void)resumePlayback { [self startPlayback]; }
- (void)pausePlayback
{
    [_usbWorker pause];
    if (_audioDriver) _audioDriver->stopPlayback();
    @synchronized(self) { [_engine pausePlayback]; }
}
- (void)stopPlayback
{
    [_usbWorker stop];
    if (_audioDriver) _audioDriver->stopPlayback();
    @synchronized(self) { [_engine stopPlaybackWithError:NULL]; }
}
- (void)stopEmuEngine { [self stopPlayback]; }
- (BOOL)isPlaying { @synchronized(self) { return _engine.isPlaying; } }

- (void)fillBufferUSB
{
    @synchronized(self) {
        if (_engine.isHardwareOutput && _engine.isPlaying) {
            NSError *error = nil;
            if (![_engine runHardwareForCycles:2000 error:&error]) {
                [_usbWorker pause];
            }
            _lastError = error;
        }
    }
}

- (void)fillBuffer:(void *)buffer withLen:(int)length
{
    if (!buffer || length <= 0) return;
    @synchronized(self) {
        memset(buffer, 0, length);
        if (!_engine.isTuneLoaded || _engine.isHardwareOutput) return;
        [_engine startPlayback]; // Offline export and Quick Look also render on demand.
        NSUInteger frames = length / sizeof(int16_t);
        NSError *error = nil;
        if (_oversampling == 1) {
            [_engine renderIntoBuffer:static_cast<int16_t *>(buffer) frames:frames error:&error];
        } else {
            _oversampled.resize(frames * _oversampling);
            [_engine renderIntoBuffer:_oversampled.data() frames:_oversampled.size() error:&error];
            auto output = static_cast<int16_t *>(buffer);
            for (NSUInteger frame = 0; frame < frames; ++frame) {
                int32_t sum = 0;
                for (NSUInteger sample = 0; sample < _oversampling; ++sample)
                    sum += _oversampled[frame * _oversampling + sample];
                output[frame] = sum / static_cast<int32_t>(_oversampling);
            }
        }
        _lastError = error;
    }
}
- (int)getTempo { return _tempo; }
- (void)setTempo:(int)tempo
{
    @synchronized(self) {
        _tempo = std::clamp(tempo, 0, 100);
        int divisor = std::max(5, 200 - _tempo * 2);
        [_engine setPlaybackRate:100.0 / divisor error:NULL];
    }
}
- (NSUInteger)installedSIDCount
{
    @synchronized(self) { return _engine.installedSIDCount; }
}

- (uint16_t)sidAddressAtIndex:(NSUInteger)index
{
    @synchronized(self) { return [_metadata addressForSIDAtIndex:index]; }
}

- (NSData *)registersForSIDAtIndex:(NSUInteger)index
{
    @synchronized(self) { return [_engine registersForSIDAtIndex:index]; }
}

- (SPVoiceMix)voiceMixForSIDAtIndex:(NSUInteger)index
{
    @synchronized(self) {
        return index < _voiceMixes.size() ? _voiceMixes[index] : SPVoiceMix{};
    }
}

- (void)setVoiceMix:(SPVoiceMix)mix forSIDAtIndex:(NSUInteger)index
{
    @synchronized(self) {
        if (index >= _engine.installedSIDCount) return;
        if (index >= _voiceMixes.size()) {
            _voiceMixes.resize(index + 1);
        }
        _voiceMixes[index] = mix;
        for (NSUInteger voice = 0; voice < 3; ++voice) {
            [_engine setVoice:voice muted:SPVoiceIsMuted(mix, voice) forSIDAtIndex:index];
        }
    }
}

- (float)volumeForVoice:(NSUInteger)voice forSIDAtIndex:(NSUInteger)index
{
    @synchronized(self) { return [_engine volumeForVoice:voice forSIDAtIndex:index]; }
}

- (void)setVoice:(NSUInteger)voice volume:(float)volume forSIDAtIndex:(NSUInteger)index
{
    @synchronized(self) {
        if (index < _engine.installedSIDCount) {
            [_engine setVoice:voice volume:volume forSIDAtIndex:index];
        }
    }
}

- (BOOL)isTuneLoaded { @synchronized(self) { return _engine.isTuneLoaded; } }
- (int)getPlaybackSeconds { @synchronized(self) { return (int)_engine.playbackTime; } }
- (int)getCurrentSubtune { return (int)_metadata.currentSubtune; }
- (int)getSubtuneCount { return (int)_metadata.subtuneCount; }
- (int)getDefaultSubtune { return (int)_metadata.defaultSubtune; }
- (int)hasTuneInformationStrings { return _metadata != nil; }
- (const char *)getCurrentTitle { return [_metadata.title cStringUsingEncoding:NSISOLatin1StringEncoding] ?: ""; }
- (const char *)getCurrentAuthor { return [_metadata.author cStringUsingEncoding:NSISOLatin1StringEncoding] ?: ""; }
- (const char *)getCurrentReleaseInfo { return [_metadata.releaseInfo cStringUsingEncoding:NSISOLatin1StringEncoding] ?: ""; }
- (unsigned short)getCurrentLoadAddress { return _metadata.loadAddress; }
- (unsigned short)getCurrentInitAddress { return _metadata.initAddress; }
- (unsigned short)getCurrentPlayAddress { return _metadata.playAddress; }
- (unsigned short)getSidChips { return _metadata.sidCount; }
- (const char *)getCurrentFormat { return _metadata.format.UTF8String ?: ""; }
- (int)getCurrentFileSize { return (int)_metadata.fileSize; }
- (PlaybackSettings *)getCurrentPlaybackSettings { return &_settings; }
- (char *)getTuneBuffer:(int *)length { if (length) *length = (int)_data.length; return (char *)_data.mutableBytes; }

- (int)getSIDModelFromTune { return (int)[_metadata modelForSIDAtIndex:0]; }
- (const char *)getCurrentChipModel
{
    SIDChipModel model = [_metadata modelForSIDAtIndex:0];
    if (model == SIDChipModelMOS6581) return self.sChipModel6581;
    if (model == SIDChipModelMOS8580) return self.sChipModel8580;
    return self.sChipModelUnknown;
}
- (BOOL)isUsbDeviceActive { @synchronized(self) { return _engine.isHardwareOutput; } }
- (BOOL)usbError { @synchronized(self) { return _engine.isHardwareOutput && _lastError != nil; } }
- (void)releaseUSBDevices
{
    [self stopPlayback];
    @synchronized(self) { [_engine unloadTune]; _metadata = nil; }
}
- (void)reconnectVendorId:(uint16_t)vendor productId:(uint16_t)product { (void)vendor; (void)product; }
- (void)disconnectVendorId:(uint16_t)vendor productId:(uint16_t)product
{
    if (self.isUsbDeviceActive) {
        [self pausePlayback];
        @synchronized(self) {
            _lastError = [NSError errorWithDomain:SIDPlayerErrorDomain code:SIDPlayerErrorBackendUnavailable
                                        userInfo:@{NSLocalizedDescriptionKey: @"USB SID device disconnected."}];
        }
    }
}
@end
