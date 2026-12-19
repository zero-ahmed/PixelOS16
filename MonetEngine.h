#import <UIKit/UIKit.h>

@interface MonetEngine : NSObject

@property (nonatomic, assign, readonly) CGFloat seedHue;
@property (nonatomic, assign, readonly) CGFloat seedSaturation;
@property (nonatomic, assign, readonly) BOOL hasWallpaperSeed;

+ (instancetype)sharedEngine;

- (void)reloadFromWallpaper;

- (UIColor *)accentPrimaryColor:(BOOL)isDark;
- (UIColor *)sliderTrackBackgroundColor:(BOOL)isDark;
- (UIColor *)sliderTrackLineColor:(BOOL)isDark;
- (UIColor *)sliderHandleColor:(BOOL)isDark;

- (UIColor *)activeTileColor:(BOOL)isDark;
- (UIColor *)activeTileGlyphColor:(BOOL)isDark;
- (UIColor *)inactiveTileColor:(BOOL)isDark;
- (UIColor *)inactiveTileGlyphColor:(BOOL)isDark;

@end
