#import <UIKit/UIKit.h>

@interface MonetEngine : NSObject

@property (nonatomic, assign, readonly) CGFloat seedHue;
@property (nonatomic, assign, readonly) CGFloat seedSaturation;
@property (nonatomic, assign) NSInteger accentPreset; // 0-4 presets, 5 = Custom Color
@property (nonatomic, copy) NSString *customAccentHex;
@property (nonatomic, assign) BOOL useCustomSliderBg;
@property (nonatomic, copy) NSString *customSliderBgHex;

+ (instancetype)sharedEngine;

- (void)applyPreset:(NSInteger)preset;
- (void)applyPreset:(NSInteger)preset customHex:(NSString *)hex;
- (void)applySliderBgCustom:(BOOL)enabled hex:(NSString *)hex;

- (UIColor *)accentPrimaryColor:(BOOL)isDark;
- (UIColor *)sliderTrackBackgroundColor:(BOOL)isDark;
- (UIColor *)sliderTrackLineColor:(BOOL)isDark;
- (UIColor *)sliderHandleColor:(BOOL)isDark;

- (UIColor *)activeTileColor:(BOOL)isDark;
- (UIColor *)activeTileGlyphColor:(BOOL)isDark;
- (UIColor *)inactiveTileColor:(BOOL)isDark;
- (UIColor *)inactiveTileGlyphColor:(BOOL)isDark;

@end
