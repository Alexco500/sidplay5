#import "SPInfoContainerView.h"
#import "SPMixerView.h"
#import "SPPlayerWindow.h"
#import "SPPlaybackSession.h"
#import "SPPreferencesController.h"

@interface SPMixerView ()
@property (nonatomic, weak) IBOutlet NSTextField *voice1Label;
@property (nonatomic, weak) IBOutlet NSTextField *voice2Label;
@property (nonatomic, weak) IBOutlet NSTextField *voice3Label;
@property (nonatomic, weak) IBOutlet NSSlider *voice1Slider;
@property (nonatomic, weak) IBOutlet NSSlider *voice2Slider;
@property (nonatomic, weak) IBOutlet NSSlider *voice3Slider;
@property (nonatomic, weak) IBOutlet NSButton *voice1Mute;
@property (nonatomic, weak) IBOutlet NSButton *voice2Mute;
@property (nonatomic, weak) IBOutlet NSButton *voice3Mute;
@property (nonatomic, weak) IBOutlet NSButton *voice1Solo;
@property (nonatomic, weak) IBOutlet NSButton *voice2Solo;
@property (nonatomic, weak) IBOutlet NSButton *voice3Solo;
@end

@implementation SPMixerView {
    NSArray<NSButton *> *_muteButtons;
    NSArray<NSButton *> *_soloButtons;
    NSArray<NSSlider *> *_voiceSliders;
}

- (void)awakeFromNib
{
    [super awakeFromNib];

    index = MIXER_CONTAINER_INDEX;
    height = 120.0f;
    [self setCollapsed:gPreferences.mMixerCollapsed];

    _muteButtons = @[self.voice1Mute, self.voice2Mute, self.voice3Mute];
    _soloButtons = @[self.voice1Solo, self.voice2Solo, self.voice3Solo];
    _voiceSliders = @[self.voice1Slider, self.voice2Slider, self.voice3Slider];
    for (NSUInteger voice = 0; voice < _muteButtons.count; ++voice) {
        _muteButtons[voice].tag = voice;
        _soloButtons[voice].tag = voice;
        _voiceSliders[voice].tag = voice;
        [_muteButtons[voice] setButtonType:NSButtonTypePushOnPushOff];
        [_soloButtons[voice] setButtonType:NSButtonTypePushOnPushOff];
        _muteButtons[voice].bezelStyle = NSBezelStyleAccessoryBar;
        _soloButtons[voice].bezelStyle = NSBezelStyleAccessoryBar;
        [_voiceSliders[voice] setAccessibilityLabel:[NSString stringWithFormat:@"Voice %lu volume", (unsigned long)(voice + 1)]];
        [_muteButtons[voice] setAccessibilityLabel:[NSString stringWithFormat:@"Mute voice %lu", (unsigned long)(voice + 1)]];
        [_soloButtons[voice] setAccessibilityLabel:[NSString stringWithFormat:@"Solo voice %lu", (unsigned long)(voice + 1)]];
    }
    [self refreshVoiceControls];
    [container addInfoView:self atIndex:index];
}

- (void)containerBackgroundChanged:(NSNotification *)notification
{
    [super containerBackgroundChanged:notification];
    NSColor *color = container.hasDarkBackground ? NSColor.whiteColor : NSColor.blackColor;
    self.voice1Label.textColor = color;
    self.voice2Label.textColor = color;
    self.voice3Label.textColor = color;
}

- (void)refreshVoiceControls
{
    SPPlaybackSession *player = container.ownerWindow.player;
    const NSUInteger chip = container.selectedSIDIndex;
    const BOOL enabled = chip < player.installedSIDCount;
    const BOOL hardwareOutput = player.isUsbDeviceActive;
    const SPVoiceMix mix = enabled ? [player voiceMixForSIDAtIndex:chip] : (SPVoiceMix){0};
    for (NSUInteger voice = 0; voice < _muteButtons.count; ++voice) {
        const NSUInteger bit = 1u << voice;
        const BOOL muted = (mix.muted & bit) != 0;
        const BOOL soloed = (mix.solo & bit) != 0;
        const BOOL silenced = SPVoiceIsMuted(mix, voice);
        _muteButtons[voice].enabled = enabled;
        _soloButtons[voice].enabled = enabled;
        _muteButtons[voice].state = muted ? NSControlStateValueOn : NSControlStateValueOff;
        _soloButtons[voice].state = soloed ? NSControlStateValueOn : NSControlStateValueOff;
        _muteButtons[voice].bezelColor = muted ? NSColor.controlAccentColor : nil;
        _soloButtons[voice].bezelColor = soloed ? NSColor.controlAccentColor : nil;
        _voiceSliders[voice].enabled = enabled && !hardwareOutput && !silenced;
        _voiceSliders[voice].toolTip = hardwareOutput ? @"Voice volume is available with software playback." : nil;
        _voiceSliders[voice].floatValue = silenced ? 0.f : [player volumeForVoice:voice forSIDAtIndex:chip];
    }
}

- (IBAction)changeVoiceVolume:(NSSlider *)sender
{
    [container.ownerWindow.player setVoice:sender.tag volume:sender.floatValue forSIDAtIndex:container.selectedSIDIndex];
}

- (IBAction)toggleMute:(NSButton *)sender
{
    SPPlaybackSession *player = container.ownerWindow.player;
    const NSUInteger chip = container.selectedSIDIndex;
    SPVoiceMix mix = [player voiceMixForSIDAtIndex:chip];
    mix.muted ^= 1u << sender.tag;
    [player setVoiceMix:mix forSIDAtIndex:chip];
    [self refreshVoiceControls];
}

- (IBAction)toggleSolo:(NSButton *)sender
{
    SPPlaybackSession *player = container.ownerWindow.player;
    const NSUInteger chip = container.selectedSIDIndex;
    SPVoiceMix mix = [player voiceMixForSIDAtIndex:chip];
    const NSUInteger bit = 1u << sender.tag;
    mix.solo = mix.solo == bit ? 0 : bit;
    [player setVoiceMix:mix forSIDAtIndex:chip];
    [self refreshVoiceControls];
}
@end
