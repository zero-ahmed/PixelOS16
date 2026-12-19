#import "MonetEngine.h"
#import <CoreGraphics/CoreGraphics.h>
#import <dlfcn.h>
#import <objc/runtime.h>

@interface MonetEngine ()
@property (nonatomic, assign) CGFloat seedHue;
@property (nonatomic, assign) CGFloat seedSaturation;
@property (nonatomic, assign) BOOL hasWallpaperSeed;
@property (nonatomic, assign) NSTimeInterval lastExtractTime;
@end

@implementation MonetEngine

+ (instancetype)sharedEngine {
    static MonetEngine *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (instancetype)init {
    if ((self = [super init])) {
        _seedHue = 0.60; // Calm Pixel Blue fallback
        _seedSaturation = 0.42;
        _hasWallpaperSeed = NO;
        [self reloadFromWallpaper];
    }
    return self;
}

- (UIImage *)safeReadWallpaperImage {
    // 1. Try SpringBoard's active SBWallpaperController image directly
    @try {
        Class wcCls = objc_getClass("SBWallpaperController");
        if (wcCls && [wcCls respondsToSelector:@selector(sharedInstance)]) {
            id wc = [wcCls performSelector:@selector(sharedInstance)];
            for (NSString *key in @[@"homeScreenWallpaperView", @"lockScreenWallpaperView", @"activeWallpaperView"]) {
                id wv = nil;
                @try { wv = [wc valueForKey:key]; } @catch (NSException *e) {}
                if (!wv) continue;
                for (NSString *imgKey in @[@"contentImage", @"wallpaperImage", @"image"]) {
                    id img = nil;
                    @try { img = [wv valueForKey:imgKey]; } @catch (NSException *e) {}
                    if ([img isKindOfClass:[UIImage class]]) {
                        return (UIImage *)img;
                    }
                }
            }
        }
    } @catch (NSException *e) {}

    // 2. Fallback: read iOS cpbitmap wallpaper files via AppSupport CPBitmapCreateImagesFromData
    void *appSup = dlopen("/System/Library/PrivateFrameworks/AppSupport.framework/AppSupport", RTLD_LAZY);
    if (appSup) {
        typedef CFArrayRef (*CPBitmapFn)(CFDataRef, void *, int, void *);
        CPBitmapFn createImgs = (CPBitmapFn)dlsym(appSup, "CPBitmapCreateImagesFromData");
        if (createImgs) {
            for (NSString *path in @[
                @"/var/mobile/Library/SpringBoard/HomeBackground.cpbitmap",
                @"/var/mobile/Library/SpringBoard/LockBackground.cpbitmap"
            ]) {
                NSData *data = [NSData dataWithContentsOfFile:path];
                if (!data.length) continue;
                CFArrayRef arr = createImgs((__bridge CFDataRef)data, NULL, 1, NULL);
                if (arr) {
                    NSArray *imgs = (__bridge_transfer NSArray *)arr;
                    if (imgs.count > 0) {
                        CGImageRef cgImg = (__bridge CGImageRef)imgs.firstObject;
                        if (cgImg) return [UIImage imageWithCGImage:cgImg];
                    }
                }
            }
        }
    }
    return nil;
}

- (void)reloadFromWallpaper {
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    if (self.hasWallpaperSeed && (now - self.lastExtractTime) < 1.5) return;
    self.lastExtractTime = now;

    UIImage *wp = [self safeReadWallpaperImage];
    if (!wp || !wp.CGImage) {
        return;
    }

    const size_t dim = 24;
    uint8_t pixels[dim * dim * 4];
    memset(pixels, 0, sizeof(pixels));

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pixels, dim, dim, 8, dim * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) return;

    CGContextDrawImage(ctx, CGRectMake(0, 0, dim, dim), wp.CGImage);
    CGContextRelease(ctx);

    // Lightweight 36-bin chromatic hue histogram (simplified Android 13 Monet scoring)
    enum { bins = 36 };
    double binWeight[bins] = {0};
    double binHueSin[bins] = {0};
    double binHueCos[bins] = {0};
    double binSat[bins] = {0};
    double totalWeight = 0.0;

    for (size_t i = 0; i < dim * dim; i++) {
        CGFloat r = pixels[i * 4 + 0] / 255.0;
        CGFloat g = pixels[i * 4 + 1] / 255.0;
        CGFloat b = pixels[i * 4 + 2] / 255.0;

        CGFloat maxC = fmax(r, fmax(g, b));
        CGFloat minC = fmin(r, fmin(g, b));
        CGFloat delta = maxC - minC;
        CGFloat val = maxC;
        CGFloat sat = (maxC > 0.001) ? (delta / maxC) : 0.0;

        // Ignore near-black, near-white, or muddy neutral pixels
        if (val < 0.14 || (val > 0.94 && sat < 0.16) || sat < 0.12) continue;

        CGFloat hue = 0.0;
        if (delta > 0.0001) {
            if (maxC == r) {
                hue = fmod((g - b) / delta, 6.0);
                if (hue < 0) hue += 6.0;
            } else if (maxC == g) {
                hue = ((b - r) / delta) + 2.0;
            } else {
                hue = ((r - g) / delta) + 4.0;
            }
            hue /= 6.0;
        }

        int bin = ((int)(hue * bins)) % bins;
        double w = pow(sat, 1.8) * (0.4 + 0.6 * val);
        double rad = hue * M_PI * 2.0;
        binWeight[bin] += w;
        binHueSin[bin] += sin(rad) * w;
        binHueCos[bin] += cos(rad) * w;
        binSat[bin] += sat * w;
        totalWeight += w;
    }

    if (totalWeight > 0.25) {
        int best = 0;
        double bestScore = -1.0;
        for (int i = 0; i < bins; i++) {
            // Smooth score with immediate neighboring hue bins
            int prev = (i - 1 + bins) % bins;
            int next = (i + 1) % bins;
            double score = binWeight[i] + 0.45 * (binWeight[prev] + binWeight[next]);
            if (score > bestScore) {
                bestScore = score;
                best = i;
            }
        }
        double w = binWeight[best];
        if (w > 0.001) {
            double avgHue = atan2(binHueSin[best], binHueCos[best]) / (M_PI * 2.0);
            if (avgHue < 0) avgHue += 1.0;
            double avgSat = binSat[best] / w;
            self.seedHue = avgHue;
            // Keep saturation tasteful & calm like Android 13 Monet (never garish neon)
            self.seedSaturation = fmax(0.18, fmin(0.45, avgSat * 0.65));
            self.hasWallpaperSeed = YES;
        }
    }
}

#pragma mark - Android 13 Monet Tonal Palette

- (UIColor *)accentPrimaryColor:(BOOL)isDark {
    // Calm Material You slider active tone (muted pastel in dark mode, clean mid-tone in light mode)
    CGFloat s = fmax(0.18, fmin(0.42, self.seedSaturation));
    return isDark
        ? [UIColor colorWithHue:self.seedHue saturation:s brightness:0.88 alpha:0.95]
        : [UIColor colorWithHue:self.seedHue saturation:fmin(0.50, s * 1.15) brightness:0.60 alpha:0.95];
}

- (UIColor *)sliderTrackBackgroundColor:(BOOL)isDark {
    CGFloat s = fmin(0.12, self.seedSaturation * 0.30);
    return isDark
        ? [UIColor colorWithHue:self.seedHue saturation:s brightness:0.16 alpha:0.90]
        : [UIColor colorWithHue:self.seedHue saturation:s brightness:0.26 alpha:0.78];
}

- (UIColor *)sliderTrackLineColor:(BOOL)isDark {
    return [UIColor colorWithWhite:1.0 alpha:isDark ? 0.30 : 0.38];
}

- (UIColor *)sliderHandleColor:(BOOL)isDark {
    return isDark
        ? [UIColor colorWithHue:self.seedHue saturation:fmin(0.16, self.seedSaturation * 0.35) brightness:0.14 alpha:0.95]
        : [UIColor whiteColor];
}

- (UIColor *)activeTileColor:(BOOL)isDark {
    // Soft Monet-tinted near-white pill (calm like Torch, subtly reflecting wallpaper hue)
    CGFloat s = self.hasWallpaperSeed ? fmin(0.14, self.seedSaturation * 0.35) : 0.0;
    return [UIColor colorWithHue:self.seedHue saturation:s brightness:0.96 alpha:0.98];
}

- (UIColor *)activeTileGlyphColor:(BOOL)isDark {
    CGFloat s = self.hasWallpaperSeed ? fmin(0.28, self.seedSaturation * 0.65) : 0.0;
    return [UIColor colorWithHue:self.seedHue saturation:s brightness:0.10 alpha:1.0];
}

- (UIColor *)inactiveTileColor:(BOOL)isDark {
    CGFloat s = self.hasWallpaperSeed ? fmin(0.12, self.seedSaturation * 0.28) : 0.0;
    return isDark
        ? [UIColor colorWithHue:self.seedHue saturation:s brightness:0.12 alpha:0.92]
        : [UIColor colorWithHue:self.seedHue saturation:s brightness:0.25 alpha:0.80];
}

- (UIColor *)inactiveTileGlyphColor:(BOOL)isDark {
    return [UIColor whiteColor];
}

@end
