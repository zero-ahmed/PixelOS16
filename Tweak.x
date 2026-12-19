#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <rootless.h>
#import "HapticsManager.h"

static NSString *const kPixelPrefsSuite = @"com.zeroahmed.pixelos16";
static NSString *const kPixelReloadNotification = @"com.zeroahmed.pixelos16/reloadPrefs";

// Preferences
static BOOL prefEnabled = YES;
static BOOL prefPureAMOLED = NO;
static NSInteger prefAccentPreset = 0; // 0: Pixel Blue, 1: Lineage Teal, 2: Sage Green, 3: Lavender, 4: Terracotta
static BOOL prefPillTiles = YES;
static BOOL prefLiveSubtitles = YES;
static BOOL prefQSHeader = YES;
static BOOL prefMaterialSliders = YES;

static void loadPreferences(void) {
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kPixelPrefsSuite];
    [prefs registerDefaults:@{
        @"enabled": @YES,
        @"pureAMOLED": @NO,
        @"accentPreset": @0,
        @"pillTiles": @YES,
        @"liveSubtitles": @YES,
        @"qsHeader": @YES,
        @"materialSliders": @YES
    }];

    prefEnabled = [prefs boolForKey:@"enabled"];
    prefPureAMOLED = [prefs boolForKey:@"pureAMOLED"];
    prefAccentPreset = [prefs integerForKey:@"accentPreset"];
    prefPillTiles = [prefs boolForKey:@"pillTiles"];
    prefLiveSubtitles = [prefs boolForKey:@"liveSubtitles"];
    prefQSHeader = [prefs boolForKey:@"qsHeader"];
    prefMaterialSliders = [prefs boolForKey:@"materialSliders"];

    [[HapticsManager sharedManager] reloadPreferences];
}

static void reloadPrefsCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    loadPreferences();
}

static UIColor *pixelColorFromHex(uint32_t hex, CGFloat alpha) {
    return [UIColor colorWithRed:((hex >> 16) & 0xFF) / 255.0
                           green:((hex >> 8) & 0xFF) / 255.0
                            blue:(hex & 0xFF) / 255.0
                           alpha:alpha];
}

static UIColor *pixelInactiveTileColor(BOOL isDark) {
    return isDark ? pixelColorFromHex(0x14161A, 0.92) : pixelColorFromHex(0x3C4043, 0.78);
}

static void pixel_applyPillCorner(UIView *view) {
    if (!view || view.bounds.size.width <= 0 || view.bounds.size.height <= 0) return;
    CGFloat radius = MIN(view.bounds.size.width, view.bounds.size.height) / 2.0;
    view.layer.cornerRadius = radius;
    if (@available(iOS 13.0, *)) {
        view.layer.cornerCurve = kCACornerCurveCircular;
    }
    view.layer.masksToBounds = YES;
}

static void pixel_roundSliderHierarchy(UIView *slider) {
    if (!slider || slider.bounds.size.width <= 0 || slider.bounds.size.height <= 0) return;
    CGFloat radius = MIN(slider.bounds.size.width, slider.bounds.size.height) / 2.0;
    pixel_applyPillCorner(slider);

    // Round internal background / material views so no squircle draws behind the circular pill
    for (UIView *sub in slider.subviews) {
        NSString *cls = NSStringFromClass([sub class]);
        if ([cls containsString:@"MaterialView"] || [cls containsString:@"Background"] || [cls containsString:@"Track"]) {
            if (sub.bounds.size.width > 0 && sub.bounds.size.height > 0) {
                sub.layer.cornerRadius = MIN(sub.bounds.size.width, sub.bounds.size.height) / 2.0;
                if (@available(iOS 13.0, *)) {
                    sub.layer.cornerCurve = kCACornerCurveCircular;
                }
                sub.layer.masksToBounds = YES;
            }
        }
    }

    // Walk up to Control Center / Volume HUD containers and force the exact same circular pill curve
    UIView *parent = slider.superview;
    int depth = 0;
    while (parent && depth < 6) {
        NSString *cls = NSStringFromClass([parent class]);
        if ([cls isEqualToString:@"CCUIContentModuleContentContainerView"] ||
            [cls containsString:@"ElasticVolume"] ||
            [cls containsString:@"ElasticSlider"] ||
            [cls containsString:@"VolumeSlider"]) {
            if (parent.bounds.size.width > 0 && parent.bounds.size.height > 0) {
                CGFloat pRadius = MIN(parent.bounds.size.width, parent.bounds.size.height) / 2.0;
                // Only apply circular curve to capsule-shaped containers (not expanded full-screen overlay)
                if (pRadius <= radius + 14.0) {
                    parent.layer.cornerRadius = pRadius;
                    if (@available(iOS 13.0, *)) {
                        parent.layer.cornerCurve = kCACornerCurveCircular;
                    }
                    parent.layer.masksToBounds = YES;
                    for (UIView *psub in parent.subviews) {
                        NSString *pcls = NSStringFromClass([psub class]);
                        if ([pcls containsString:@"MaterialView"] || [pcls containsString:@"Background"]) {
                            psub.layer.cornerRadius = pRadius;
                            if (@available(iOS 13.0, *)) {
                                psub.layer.cornerCurve = kCACornerCurveCircular;
                            }
                            psub.layer.masksToBounds = YES;
                        }
                    }
                }
            }
            if ([cls isEqualToString:@"CCUIContentModuleContentContainerView"]) break;
        }
        parent = parent.superview;
        depth++;
    }
}

static void pixel_applyMonochromeTintRecursive(UIView *view, UIColor *tint, BOOL forceBlackFilter) {
    Class caFilterCls = NSClassFromString(@"CAFilter");
    for (UIView *sub in view.subviews) {
        if ([sub isKindOfClass:[UIImageView class]] || [sub isKindOfClass:[UIButton class]]) {
            sub.tintColor = tint;
        } else if ([NSStringFromClass([sub class]) containsString:@"CAPackageView"] && caFilterCls) {
            if (forceBlackFilter) {
                id mono = [caFilterCls performSelector:@selector(filterWithType:) withObject:@"colorMonochrome"];
                [mono setValue:(id)[UIColor blackColor].CGColor forKey:@"inputColor"];
                [mono setValue:@1.0 forKey:@"inputAmount"];
                sub.layer.filters = @[mono];
            } else {
                sub.layer.filters = nil;
            }
        }
        if (sub.subviews.count > 0 && ![sub isKindOfClass:[UILabel class]]) {
            pixel_applyMonochromeTintRecursive(sub, tint, forceBlackFilter);
        }
    }
}

// Forward declarations for ControlCenterUI / ControlCenterUIKit
@interface CCUIModularControlCenterOverlayViewController : UIViewController
@end

@interface CCUIButtonModuleView : UIControl
@property (nonatomic, assign, getter=isSelected) BOOL selected;
@end

@interface CCUIContentModuleContentContainerView : UIView
@end

@interface CCUIContinuousSliderView : UIView
@property (nonatomic, assign) float value;
@end

@interface SBElasticSliderView : UIView
@end

@interface SBElasticVolumeViewController : UIViewController
@end

@interface SBIconView : UIView
@end

@interface SBIconListPageControl : UIPageControl
@end

@interface SBCalendarApplicationIcon : NSObject
@end

@interface _UIStatusBarSignalView : UIView
@property (nonatomic, assign) NSInteger numberOfBars;
@property (nonatomic, assign) NSInteger numberOfActiveBars;
@property (nonatomic, copy) UIColor *activeColor;
@property (nonatomic, copy) UIColor *inactiveColor;
@end

@interface _UIStatusBarCellularSignalView : _UIStatusBarSignalView
@end

@interface _UIStatusBarWifiSignalView : _UIStatusBarSignalView
@end

@interface _UIBatteryView : UIView
@property (nonatomic, assign) double chargePercent;
@property (nonatomic, copy) UIColor *fillColor;
@property (nonatomic, copy) UIColor *bodyColor;
@end

// ============================================================================
// Control Center Overlay & PixelOS QS Header
// ============================================================================
static NSInteger const kPixelQSHeaderTag = 0x50495848;

%hook CCUIModularControlCenterOverlayViewController

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    if (!prefEnabled) return;

    [[HapticsManager sharedManager] playCCPullDetent];

    BOOL isDark = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);

    if (prefQSHeader) {
        UIView *header = [self.view viewWithTag:kPixelQSHeaderTag];
        if (!header) {
            CGFloat width = self.view.bounds.size.width;
            header = [[UIView alloc] initWithFrame:CGRectMake(20, 44, width - 40, 44)];
            header.tag = kPixelQSHeaderTag;
            header.autoresizingMask = UIViewAutoresizingFlexibleWidth;

            UILabel *infoLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, width - 96, 44)];
            infoLabel.tag = kPixelQSHeaderTag + 1;
            infoLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
            infoLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
            [header addSubview:infoLabel];

            UIButton *settingsBtn = [UIButton buttonWithType:UIButtonTypeSystem];
            settingsBtn.frame = CGRectMake(width - 80, 4, 36, 36);
            settingsBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
            if (@available(iOS 13.0, *)) {
                [settingsBtn setImage:[UIImage systemImageNamed:@"gearshape.fill"] forState:UIControlStateNormal];
            }
            settingsBtn.layer.cornerRadius = 18;
            [settingsBtn addTarget:self action:@selector(pixel_openSettings) forControlEvents:UIControlEventTouchUpInside];
            [header addSubview:settingsBtn];

            [self.view addSubview:header];
        }

        UILabel *infoLabel = (UILabel *)[header viewWithTag:kPixelQSHeaderTag + 1];
        NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"EEE, MMM d";
        infoLabel.text = [fmt stringFromDate:[NSDate date]];
        infoLabel.textColor = isDark ? [UIColor whiteColor] : [UIColor labelColor];
        header.alpha = 1.0;

        for (UIView *sub in header.subviews) {
            if ([sub isKindOfClass:[UIButton class]]) {
                sub.tintColor = isDark ? [UIColor whiteColor] : [UIColor blackColor];
            }
        }
    }
}

- (void)dismissAnimated:(BOOL)animated withCompletionHandler:(id)completion {
    UIView *header = [self.view viewWithTag:kPixelQSHeaderTag];
    if (header) {
        header.alpha = 0.0;
    }
    %orig;
}

- (void)setOverlayPresentationProgress:(double)progress {
    %orig;
    UIView *header = [self.view viewWithTag:kPixelQSHeaderTag];
    if (header) {
        header.alpha = fmax(0.0, fmin(1.0, (progress - 0.5) * 2.0));
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    UIView *header = [self.view viewWithTag:kPixelQSHeaderTag];
    if (header) {
        if (animated) {
            [UIView animateWithDuration:0.12 animations:^{
                header.alpha = 0.0;
            }];
        } else {
            header.alpha = 0.0;
        }
    }
}

%new
- (void)pixel_openSettings {
    [[HapticsManager sharedManager] playQSTileToggle:YES];
    NSURL *url = [NSURL URLWithString:@"App-Prefs:"];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

%end

// ============================================================================
// 2x1 Stadium/Pill QS Tiles + Material You Colors + Live Subtitles
// ============================================================================
static NSInteger const kPixelQSTitleTag = 0x50495854;

%hook CCUIButtonModuleView

- (void)layoutSubviews {
    %orig;
    if (!prefEnabled || !prefPillTiles) return;

    CGRect bounds = self.bounds;
    if (bounds.size.height > 0) {
        pixel_applyPillCorner(self);
    }

    BOOL isDark = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    BOOL active = self.isSelected;
    for (UIView *sub in self.subviews) {
        if ([NSStringFromClass([sub class]) containsString:@"MaterialView"]) {
            sub.hidden = YES;
        }
    }

    // All QS tiles use the same inverted torch style: gray bg + white icon (off) -> white bg + black icon (on)
    self.backgroundColor = active ? [UIColor whiteColor] : pixelInactiveTileColor(isDark);
    UIColor *glyphTint = active ? [UIColor blackColor] : [UIColor whiteColor];
    self.tintColor = glyphTint;
    pixel_applyMonochromeTintRecursive(self, glyphTint, active);

    UIView *container = self.superview;
    while (container && ![NSStringFromClass([container class]) isEqualToString:@"CCUIContentModuleContentContainerView"]) {
        container = container.superview;
    }
    if (container) {
        container.layer.cornerRadius = self.layer.cornerRadius;
        if (@available(iOS 13.0, *)) {
            container.layer.cornerCurve = kCACornerCurveCircular;
        }
        container.layer.masksToBounds = YES;
        for (UIView *sub in container.subviews) {
            if ([NSStringFromClass([sub class]) containsString:@"MaterialView"]) {
                sub.hidden = YES;
            }
        }
    }

    if (prefLiveSubtitles && bounds.size.width >= bounds.size.height * 1.4) {
        UILabel *subLabel = (UILabel *)[self viewWithTag:kPixelQSTitleTag];
        if (!subLabel) {
            subLabel = [[UILabel alloc] initWithFrame:CGRectMake(bounds.size.height * 0.85, bounds.size.height * 0.52, bounds.size.width - bounds.size.height, 14)];
            subLabel.tag = kPixelQSTitleTag;
            subLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
            [self addSubview:subLabel];
        }
        subLabel.text = active ? @"On" : @"Off";
        subLabel.textColor = active
            ? [UIColor colorWithWhite:0.0 alpha:0.75]
            : (isDark ? pixelColorFromHex(0xC4C7C5, 0.85) : pixelColorFromHex(0x444746, 0.85));
    }
}

- (void)setSelected:(BOOL)selected {
    BOOL changed = (self.isSelected != selected);
    %orig;
    if (!prefEnabled) return;

    if (changed) {
        [[HapticsManager sharedManager] playQSTileToggle:selected];
    }
    [self setNeedsLayout];
}

%end

// ============================================================================
// Material 3 Pill Sliders & 5% Step Taptic Ticks
// ============================================================================
%hook CCUIContinuousSliderView

- (void)layoutSubviews {
    %orig;
    if (!prefEnabled || !prefMaterialSliders) return;
    pixel_roundSliderHierarchy(self);
}

- (void)setValue:(float)value {
    %orig;
    if (!prefEnabled) return;
    [[HapticsManager sharedManager] playSliderTickForValue:value];
}

%end

// ============================================================================
// Hardware Volume HUD Sidebar (eliminate squircle double-drawing)
// ============================================================================
%hook SBElasticSliderView

- (void)layoutSubviews {
    %orig;
    if (!prefEnabled || !prefMaterialSliders) return;
    pixel_roundSliderHierarchy(self);
}

%end

%hook SBElasticVolumeViewController

- (void)viewDidLayoutSubviews {
    %orig;
    if (!prefEnabled || !prefMaterialSliders) return;
    for (UIView *sub in self.view.subviews) {
        NSString *cls = NSStringFromClass([sub class]);
        if ([cls containsString:@"Slider"] || [cls containsString:@"MaterialView"] || [cls containsString:@"Container"]) {
            if (sub.bounds.size.width > 0 && sub.bounds.size.height > 0 && MIN(sub.bounds.size.width, sub.bounds.size.height) < 120.0) {
                pixel_applyPillCorner(sub);
            }
        }
    }
}

%end

// ============================================================================
// SpringBoard & LockScreen Taptic Haptics
// ============================================================================
%hook SBIconView

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    if (prefEnabled) {
        [[HapticsManager sharedManager] playSpringBoardAction];
    }
}

%end

%hook SBIconListPageControl

- (void)setCurrentPage:(NSInteger)currentPage {
    NSInteger prev = self.currentPage;
    %orig;
    if (prefEnabled && prev != currentPage) {
        [[HapticsManager sharedManager] playSpringBoardAction];
    }
}

%end

%hook SBLockScreenManager

- (void)lockUIFromSource:(int)source withOptions:(id)options {
    %orig;
    if (prefEnabled) {
        [[HapticsManager sharedManager] playLockUnlockPulse];
    }
}

%end

%ctor {
    loadPreferences();
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        reloadPrefsCallback,
        (__bridge CFStringRef)kPixelReloadNotification,
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately
    );
}
