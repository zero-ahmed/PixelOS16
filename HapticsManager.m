#import "HapticsManager.h"
#import <AudioToolbox/AudioToolbox.h>

static NSString *const kPixelPrefsSuite = @"com.zeroahmed.pixelos16";

@interface HapticsManager ()
@property (nonatomic, strong) UIImpactFeedbackGenerator *lightImpact;
@property (nonatomic, strong) UIImpactFeedbackGenerator *mediumImpact;
@property (nonatomic, strong) UIImpactFeedbackGenerator *rigidImpact;
@property (nonatomic, strong) UISelectionFeedbackGenerator *selectionGenerator;
@property (nonatomic, assign) NSInteger lastSliderStep;
@end

@implementation HapticsManager

+ (instancetype)sharedManager {
    static HapticsManager *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (instancetype)init {
    if ((self = [super init])) {
        _lastSliderStep = -1;
        [self reloadPreferences];
    }
    return self;
}

- (UIImpactFeedbackGenerator *)lightImpact {
    if (!_lightImpact) {
        _lightImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    }
    return _lightImpact;
}

- (UIImpactFeedbackGenerator *)mediumImpact {
    if (!_mediumImpact) {
        _mediumImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    }
    return _mediumImpact;
}

- (UIImpactFeedbackGenerator *)rigidImpact {
    if (!_rigidImpact) {
        if (@available(iOS 13.0, *)) {
            _rigidImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid];
        } else {
            _rigidImpact = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleHeavy];
        }
    }
    return _rigidImpact;
}

- (UISelectionFeedbackGenerator *)selectionGenerator {
    if (!_selectionGenerator) {
        _selectionGenerator = [[UISelectionFeedbackGenerator alloc] init];
    }
    return _selectionGenerator;
}

- (void)reloadPreferences {
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kPixelPrefsSuite];
    NSDictionary *defaults = @{
        @"hapticsMaster": @YES,
        @"hapticStrength": @(PixelHapticStrengthMedium),
        @"hapticsQSTile": @YES,
        @"hapticsSliderTicks": @YES,
        @"hapticsCCPull": @YES,
        @"hapticsSpringBoard": @YES,
        @"hapticsLockUnlock": @YES
    };
    [prefs registerDefaults:defaults];

    self.masterEnabled = [prefs boolForKey:@"hapticsMaster"];
    self.strength = (PixelHapticStrength)[prefs integerForKey:@"hapticStrength"];
    self.qsTileHapticsEnabled = [prefs boolForKey:@"hapticsQSTile"];
    self.sliderTicksEnabled = [prefs boolForKey:@"hapticsSliderTicks"];
    self.ccPullDetentEnabled = [prefs boolForKey:@"hapticsCCPull"];
    self.springboardHapticsEnabled = [prefs boolForKey:@"hapticsSpringBoard"];
    self.lockUnlockHapticsEnabled = [prefs boolForKey:@"hapticsLockUnlock"];
}

- (UIImpactFeedbackGenerator *)activeImpactGenerator {
    switch (self.strength) {
        case PixelHapticStrengthLight:
            return self.lightImpact;
        case PixelHapticStrengthRigid:
            return self.rigidImpact;
        case PixelHapticStrengthMedium:
        default:
            return self.mediumImpact;
    }
}

- (void)playQSTileToggle:(BOOL)active {
    if (!self.masterEnabled || !self.qsTileHapticsEnabled) return;
    if (active) {
        UIImpactFeedbackGenerator *gen = [self activeImpactGenerator];
        [gen prepare];
        [gen impactOccurredWithIntensity:1.0];
    } else {
        [self.lightImpact prepare];
        [self.lightImpact impactOccurredWithIntensity:0.65];
    }
}

- (void)playSliderTickForValue:(float)value {
    if (!self.masterEnabled || !self.sliderTicksEnabled) return;
    float clamped = fmaxf(0.0f, fminf(1.0f, value));
    NSInteger step = (NSInteger)roundf(clamped * 20.0f); // 5% increments
    if (step == self.lastSliderStep) return;
    self.lastSliderStep = step;

    if (step == 0 || step == 10 || step == 20) {
        UIImpactFeedbackGenerator *gen = [self activeImpactGenerator];
        [gen prepare];
        [gen impactOccurredWithIntensity:0.95];
    } else {
        [self.selectionGenerator prepare];
        [self.selectionGenerator selectionChanged];
    }
}

- (void)playCCPullDetent {
    if (!self.masterEnabled || !self.ccPullDetentEnabled) return;
    UIImpactFeedbackGenerator *gen = [self activeImpactGenerator];
    [gen prepare];
    [gen impactOccurredWithIntensity:0.75];
}

- (void)playSpringBoardAction {
    if (!self.masterEnabled || !self.springboardHapticsEnabled) return;
    [self.lightImpact prepare];
    [self.lightImpact impactOccurredWithIntensity:(self.strength == PixelHapticStrengthRigid ? 0.8 : 0.5)];
}

- (void)playLockUnlockPulse {
    if (!self.masterEnabled || !self.lockUnlockHapticsEnabled) return;
    UIImpactFeedbackGenerator *gen = [self activeImpactGenerator];
    [gen prepare];
    [gen impactOccurredWithIntensity:0.85];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.07 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [gen impactOccurredWithIntensity:0.6];
        // Low-level Taptic fallback if SpringBoard is transitioning
        AudioServicesPlaySystemSound(1519);
    });
}

@end
