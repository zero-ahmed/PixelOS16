#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <rootless.h>
#import "HapticsManager.h"
#import "MonetEngine.h"

static NSString *const kPixelPrefsSuite = @"com.zeroahmed.pixelos16";
static NSString *const kPixelReloadNotification = @"com.zeroahmed.pixelos16/reloadPrefs";

// Preferences
static BOOL prefEnabled = YES;
static BOOL prefPureAMOLED = NO;
static NSInteger prefAccentPreset = 0; // 0: Pixel Blue, 1: Lineage Teal, 2: Sage Green, 3: Lavender, 4: Terracotta, 5: Custom Color
static NSString *prefCustomAccentHex = @"#0B57D0";
static BOOL prefUseCustomSliderBg = NO;
static NSString *prefCustomSliderBgHex = @"#1E242BE6";
static BOOL prefPillTiles = YES;
static BOOL prefLiveSubtitles = YES;
static BOOL prefQSHeader = YES;
static BOOL prefMaterialSliders = YES;
static BOOL prefSliderShowHandle = YES;
static CGFloat prefBrightnessRadius = 14.0;
static BOOL prefBrightnessSquircle = YES;
static BOOL prefVolumeRoundPill = YES;

static void loadPreferences(void) {
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kPixelPrefsSuite];
    [prefs registerDefaults:@{
        @"enabled": @YES,
        @"pureAMOLED": @NO,
        @"accentPreset": @0,
        @"customAccentHex": @"#0B57D0",
        @"useCustomSliderBg": @NO,
        @"customSliderBgHex": @"#1E242BE6",
        @"pillTiles": @YES,
        @"liveSubtitles": @YES,
        @"qsHeader": @YES,
        @"materialSliders": @YES,
        @"sliderShowHandle": @YES,
        @"brightnessCornerRadius": @14.0,
        @"brightnessSquircle": @YES,
        @"volumeRoundPill": @YES
    }];

    prefEnabled = [prefs boolForKey:@"enabled"];
    prefPureAMOLED = [prefs boolForKey:@"pureAMOLED"];
    prefAccentPreset = [prefs integerForKey:@"accentPreset"];
    prefCustomAccentHex = [prefs stringForKey:@"customAccentHex"] ?: @"#0B57D0";
    prefUseCustomSliderBg = [prefs boolForKey:@"useCustomSliderBg"];
    prefCustomSliderBgHex = [prefs stringForKey:@"customSliderBgHex"] ?: @"#1E242BE6";
    prefPillTiles = [prefs boolForKey:@"pillTiles"];
    prefLiveSubtitles = [prefs boolForKey:@"liveSubtitles"];
    prefQSHeader = [prefs boolForKey:@"qsHeader"];
    prefMaterialSliders = [prefs boolForKey:@"materialSliders"];
    prefSliderShowHandle = [prefs boolForKey:@"sliderShowHandle"];
    prefBrightnessRadius = [prefs floatForKey:@"brightnessCornerRadius"];
    prefBrightnessSquircle = [prefs boolForKey:@"brightnessSquircle"];
    prefVolumeRoundPill = [prefs boolForKey:@"volumeRoundPill"];

    [[MonetEngine sharedEngine] applyPreset:prefAccentPreset customHex:prefCustomAccentHex];
    [[MonetEngine sharedEngine] applySliderBgCustom:prefUseCustomSliderBg hex:prefCustomSliderBgHex];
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

static NSInteger const kPixelSliderOverlayTag = 0x50495853;
static NSInteger const kPixelSliderHandleTag  = 0x5049584C;

static BOOL pixel_isBrightnessSlider(UIView *slider) {
    UIResponder *resp = slider.nextResponder;
    while (resp) {
        NSString *cls = NSStringFromClass([resp class]);
        if ([cls containsString:@"Display"] || [cls containsString:@"Brightness"]) {
            return YES;
        }
        resp = resp.nextResponder;
    }
    return NO;
}

static void pixel_applyCorner(UIView *view, CGFloat radius, BOOL squircle) {
    if (!view || view.bounds.size.width <= 0 || view.bounds.size.height <= 0) return;
    CGFloat maxR = MIN(view.bounds.size.width, view.bounds.size.height) / 2.0;
    view.layer.cornerRadius = fmax(0.0, MIN(radius, maxR));
    if (@available(iOS 13.0, *)) {
        view.layer.cornerCurve = squircle ? kCACornerCurveContinuous : kCACornerCurveCircular;
    }
    view.layer.masksToBounds = YES;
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

static void pixel_sliderShape(UIView *slider, BOOL isHUD, CGFloat *outRadius, BOOL *outSquircle) {
    CGFloat maxR = MIN(slider.bounds.size.width, slider.bounds.size.height) / 2.0;
    BOOL isBrightness = (!isHUD && pixel_isBrightnessSlider(slider));
    if (isBrightness) {
        *outRadius = fmax(0.0, MIN(prefBrightnessRadius, maxR));
        *outSquircle = prefBrightnessSquircle;
    } else if (isHUD || prefVolumeRoundPill) {
        *outRadius = maxR;
        *outSquircle = NO;
    } else {
        *outRadius = fmax(0.0, MIN(prefBrightnessRadius, maxR));
        *outSquircle = prefBrightnessSquircle;
    }
}

static void pixel_updateSliderOverlay(UIView *slider, float value, BOOL isHUD) {
    if (!slider || slider.bounds.size.width <= 0 || slider.bounds.size.height <= 0) return;
    BOOL isDark = (slider.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    MonetEngine *monet = [MonetEngine sharedEngine];
    float clamped = fmaxf(0.0f, fminf(1.0f, value));

    UIView *overlay = [slider viewWithTag:kPixelSliderOverlayTag];
    if (!overlay) {
        overlay = [[UIView alloc] initWithFrame:slider.bounds];
        overlay.tag = kPixelSliderOverlayTag;
        overlay.userInteractionEnabled = NO;
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        UIView *fillView = [[UIView alloc] init];
        fillView.tag = 102;
        fillView.userInteractionEnabled = NO;
        [overlay addSubview:fillView];

        UIView *handleView = [[UIView alloc] init];
        handleView.tag = 103;
        handleView.userInteractionEnabled = NO;
        [overlay addSubview:handleView];

        [slider insertSubview:overlay atIndex:0];
    }

    // Remove legacy long track line if present
    UIView *oldLine = [overlay viewWithTag:101];
    if (oldLine) [oldLine removeFromSuperview];

    CGFloat targetR = 14.0;
    BOOL useSquircle = NO;
    pixel_sliderShape(slider, isHUD, &targetR, &useSquircle);

    overlay.frame = slider.bounds;
    overlay.backgroundColor = [monet sliderTrackBackgroundColor:isDark];
    pixel_applyCorner(overlay, targetR, useSquircle);

    UIView *fillView = [overlay viewWithTag:102];

    // Place the LineageOS 24 handle bar on slider.superview so it cleanly overhangs past the bar edges without clipping
    UIView *handleHost = slider.superview;
    UIView *handleView = handleHost ? [handleHost viewWithTag:kPixelSliderHandleTag] : nil;
    if (handleHost && !handleView) {
        handleView = [[UIView alloc] init];
        handleView.tag = kPixelSliderHandleTag;
        handleView.userInteractionEnabled = NO;
        [handleHost addSubview:handleView];
    }
    if (handleHost) {
        handleHost.layer.masksToBounds = NO;
        [handleHost bringSubviewToFront:handleView];
    }
    // Remove legacy inner handle if present
    UIView *oldInnerHandle = [overlay viewWithTag:103];
    if (oldInnerHandle) [oldInnerHandle removeFromSuperview];
    if (handleView) handleView.hidden = !prefSliderShowHandle;

    CGFloat W = overlay.bounds.size.width;
    CGFloat H = overlay.bounds.size.height;
    BOOL isVertical = (H >= W);
    CGRect sFrame = slider.frame;

    if (isVertical) {
        CGFloat gap = isHUD ? 3.5 : 4.5;
        CGFloat fillH = MAX(0.0, H * clamped - (prefSliderShowHandle && clamped > 0.02 ? gap : 0.0));
        fillView.frame = CGRectMake(0, H - fillH, W, fillH);
        fillView.backgroundColor = [monet accentPrimaryColor:isDark];

        if (prefSliderShowHandle && handleView) {
            CGFloat overhang = isHUD ? 6.0 : 8.0;
            CGFloat hH = isHUD ? 3.5 : 5.0;
            CGFloat overshootY = isHUD ? 2.0 : 3.0;
            // Travel smoothly from slightly below bottom edge to slightly above top edge
            CGFloat localY = (H + overshootY) - clamped * (H + 2.0 * overshootY);
            CGFloat barW = W;
            CGFloat effR = fmin(targetR, W / 2.0);
            if (effR > 0.5) {
                CGFloat dy = 0.0;
                if (localY < effR) {
                    dy = fmin(effR, effR - localY);
                } else if (localY > H - effR) {
                    dy = fmin(effR, localY - (H - effR));
                }
                if (dy > 0.0) {
                    CGFloat chord = sqrt(fmax(0.0, effR * effR - dy * dy));
                    barW = (W - 2.0 * effR) + 2.0 * chord;
                }
            }
            CGFloat scaledOverhang = overhang * (W > 0.0 ? (barW / W) : 1.0);
            CGFloat hW = fmax(isHUD ? 10.0 : 18.0, barW + scaledOverhang);
            CGFloat handleY = sFrame.origin.y + localY;
            handleView.frame = CGRectMake(sFrame.origin.x + (W - hW) / 2.0, handleY - hH / 2.0, hW, hH);
            handleView.layer.cornerRadius = hH / 2.0;
            handleView.backgroundColor = [monet accentPrimaryColor:isDark];
            handleView.layer.borderWidth = 0.0;
            handleView.layer.borderColor = nil;
        }
    } else {
        CGFloat gap = 4.5;
        CGFloat fillW = MAX(0.0, W * clamped - (prefSliderShowHandle && clamped > 0.02 ? gap : 0.0));
        fillView.frame = CGRectMake(0, 0, fillW, H);
        fillView.backgroundColor = [monet accentPrimaryColor:isDark];

        if (prefSliderShowHandle && handleView) {
            CGFloat overhang = 8.0;
            CGFloat hW = 5.0;
            CGFloat overshootX = 3.0;
            CGFloat localX = -overshootX + clamped * (W + 2.0 * overshootX);
            CGFloat barH = H;
            CGFloat effR = fmin(targetR, H / 2.0);
            if (effR > 0.5) {
                CGFloat dx = 0.0;
                if (localX < effR) {
                    dx = fmin(effR, effR - localX);
                } else if (localX > W - effR) {
                    dx = fmin(effR, localX - (W - effR));
                }
                if (dx > 0.0) {
                    CGFloat chord = sqrt(fmax(0.0, effR * effR - dx * dx));
                    barH = (H - 2.0 * effR) + 2.0 * chord;
                }
            }
            CGFloat scaledOverhang = overhang * (H > 0.0 ? (barH / H) : 1.0);
            CGFloat hH = fmax(18.0, barH + scaledOverhang);
            CGFloat handleX = sFrame.origin.x + localX;
            handleView.frame = CGRectMake(handleX - hW / 2.0, sFrame.origin.y + (H - hH) / 2.0, hW, hH);
            handleView.layer.cornerRadius = hW / 2.0;
            handleView.backgroundColor = [monet accentPrimaryColor:isDark];
            handleView.layer.borderWidth = 0.0;
            handleView.layer.borderColor = nil;
        }
    }
}

static void pixel_hideStockSliderChrome(UIView *view, CGFloat targetR, BOOL useSquircle) {
    for (UIView *sub in view.subviews) {
        if (sub.tag == kPixelSliderOverlayTag) continue;
        NSString *cls = NSStringFromClass([sub class]);
        // Keep the actual glyph/icon view visible
        if ([cls containsString:@"CAPackageView"] || [sub isKindOfClass:[UIImageView class]] || [cls containsString:@"Glyph"]) {
            continue;
        }
        if ([cls containsString:@"MaterialView"] ||
            [cls containsString:@"Background"] ||
            [cls containsString:@"Backdrop"] ||
            [cls containsString:@"Track"] ||
            [cls containsString:@"Fill"] ||
            [cls containsString:@"ValueIndicator"] ||
            [cls containsString:@"VisualStyling"]) {
            sub.hidden = YES;
            sub.alpha = 0.0;
            continue;
        }
        // Any remaining wrapper container gets cleared background & matched corner so no inner iOS rect shows
        if (sub.backgroundColor && ![sub.backgroundColor isEqual:[UIColor clearColor]]) {
            sub.backgroundColor = [UIColor clearColor];
        }
        if (sub.bounds.size.width > 0 && sub.bounds.size.height > 0 &&
            MIN(sub.bounds.size.width, sub.bounds.size.height) >= 24.0) {
            pixel_applyCorner(sub, targetR, useSquircle);
        }
        if (sub.subviews.count > 0) {
            pixel_hideStockSliderChrome(sub, targetR, useSquircle);
        }
    }
}

static void pixel_roundSliderHierarchy(UIView *slider, BOOL isHUD) {
    if (!slider || slider.bounds.size.width <= 0 || slider.bounds.size.height <= 0) return;
    CGFloat maxR = MIN(slider.bounds.size.width, slider.bounds.size.height) / 2.0;
    CGFloat targetR = 14.0;
    BOOL useSquircle = NO;
    pixel_sliderShape(slider, isHUD, &targetR, &useSquircle);
    pixel_applyCorner(slider, targetR, useSquircle);
    slider.backgroundColor = [UIColor clearColor];

    pixel_hideStockSliderChrome(slider, targetR, useSquircle);

    UIView *parent = slider.superview;
    int depth = 0;
    while (parent && depth < 6) {
        NSString *cls = NSStringFromClass([parent class]);
        if ([cls isEqualToString:@"CCUIContentModuleContentContainerView"] ||
            [cls containsString:@"ElasticVolume"] ||
            [cls containsString:@"ElasticSlider"] ||
            [cls containsString:@"VolumeSlider"]) {
            if (parent.bounds.size.width > 0 && parent.bounds.size.height > 0) {
                CGFloat pMaxR = MIN(parent.bounds.size.width, parent.bounds.size.height) / 2.0;
                if (pMaxR <= maxR + 18.0) {
                    CGFloat pTargetR = (isHUD || (!pixel_isBrightnessSlider(slider) && prefVolumeRoundPill)) ? pMaxR : fmax(0.0, MIN(prefBrightnessRadius, pMaxR));
                    pixel_applyCorner(parent, pTargetR, useSquircle);
                    parent.layer.masksToBounds = NO;
                    for (UIView *psub in parent.subviews) {
                        if (psub.tag == kPixelSliderHandleTag) continue;
                        NSString *pcls = NSStringFromClass([psub class]);
                        if ([pcls containsString:@"MaterialView"] || [pcls containsString:@"Background"]) {
                            psub.hidden = YES;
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

    // All QS tiles use calm Android 13 Monet monochrome-inverted style (gray+white off -> soft Monet white+dark on)
    MonetEngine *monet = [MonetEngine sharedEngine];
    self.backgroundColor = active ? [monet activeTileColor:isDark] : [monet inactiveTileColor:isDark];
    UIColor *glyphTint = active ? [monet activeTileGlyphColor:isDark] : [monet inactiveTileGlyphColor:isDark];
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
    pixel_roundSliderHierarchy(self, NO);
    pixel_updateSliderOverlay(self, self.value, NO);
}

- (void)setValue:(float)value {
    %orig;
    if (!prefEnabled) return;
    if (prefMaterialSliders) {
        pixel_updateSliderOverlay(self, value, NO);
    }
    [[HapticsManager sharedManager] playSliderTickForValue:value];
}

%end

// ============================================================================
// Hardware Volume HUD Sidebar (eliminate squircle double-drawing + track line)
// ============================================================================
%hook SBElasticSliderView

- (void)layoutSubviews {
    %orig;
    if (!prefEnabled || !prefMaterialSliders) return;
    pixel_roundSliderHierarchy(self, YES);
    float val = 0.5f;
    @try { val = [[self valueForKey:@"value"] floatValue]; } @catch (NSException *e) {}
    pixel_updateSliderOverlay(self, val, YES);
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
