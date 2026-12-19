#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, PixelHapticStrength) {
    PixelHapticStrengthLight = 0,
    PixelHapticStrengthMedium = 1,
    PixelHapticStrengthRigid = 2
};

@interface HapticsManager : NSObject

@property (nonatomic, assign) BOOL masterEnabled;
@property (nonatomic, assign) PixelHapticStrength strength;
@property (nonatomic, assign) BOOL qsTileHapticsEnabled;
@property (nonatomic, assign) BOOL sliderTicksEnabled;
@property (nonatomic, assign) BOOL ccPullDetentEnabled;
@property (nonatomic, assign) BOOL springboardHapticsEnabled;
@property (nonatomic, assign) BOOL lockUnlockHapticsEnabled;

+ (instancetype)sharedManager;
- (void)reloadPreferences;

- (void)playQSTileToggle:(BOOL)active;
- (void)playSliderTickForValue:(float)value;
- (void)playCCPullDetent;
- (void)playSpringBoardAction;
- (void)playLockUnlockPulse;

@end
