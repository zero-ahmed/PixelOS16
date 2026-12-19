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
        _seedHue = 0.60; // Calm Pixel Blue default
        _seedSaturation = 0.44;
        _hasWallpaperSeed = NO;
        _accentPreset = 0;
    }
    return self;
}

- (void)applyPreset:(NSInteger)preset {
    _accentPreset = preset;
    if (preset == 5) {
        [self reloadFromWallpaper];
        return;
    }
    // Explicit preset colors (override wallpaper Monet immediately)
    switch (preset) {
        case 1: // Lineage Teal
            self.seedHue = 0.48;
            self.seedSaturation = 0.46;
            break;
        case 2: // Sage Green
            self.seedHue = 0.34;
            self.seedSaturation = 0.40;
            break;
        case 3: // Lavender
            self.seedHue = 0.74;
            self.seedSaturation = 0.40;
            break;
        case 4: // Terracotta
            self.seedHue = 0.03;
            self.seedSaturation = 0.48;
            break;
        case 0: // Pixel Blue
        default:
            self.seedHue = 0.60;
            self.seedSaturation = 0.44;
            break;
    }
}

- (UIImage *)findImageInView:(UIView *)view depth:(int)depth {
    if (!view || depth > 5) return nil;
    if ([view isKindOfClass:[UIImageView class]]) {
        UIImage *img = ((UIImageView *)view).image;
        if (img && img.CGImage && img.size.width >= 32 && img.size.height >= 32) {
            return img;
        }
    }
    for (UIView *sub in view.subviews) {
        UIImage *found = [self findImageInView:sub depth:depth + 1];
        if (found) return found;
    }
    return nil;
}

- (UIImage *)renderViewToThumbnail:(UIView *)view {
    if (!view || view.bounds.size.width < 10 || view.bounds.size.height < 10) return nil;
    CGSize target = CGSizeMake(32, 32);
    UIGraphicsBeginImageContextWithOptions(target, YES, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) {
        UIGraphicsEndImageContext();
        return nil;
    }
    CGContextScaleCTM(ctx, target.width / view.bounds.size.width, target.height / view.bounds.size.height);
    [view.layer renderInContext:ctx];
    UIImage *thumb = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return thumb;
}

- (UIImage *)safeReadWallpaperImage {
    // Wait until SpringBoard UIApplication is fully up
    if (![UIApplication sharedApplication]) return nil;

    // 1. Live iOS 16 PaperBoard/SBWallpaperController image or rendered thumbnail
    @try {
        Class wcCls = objc_getClass("SBWallpaperController");
        if (wcCls && [wcCls respondsToSelector:@selector(sharedInstance)]) {
            id wc = [wcCls performSelector:@selector(sharedInstance)];
            for (NSString *selName in @[@"homeScreenWallpaperView", @"lockScreenWallpaperView", @"activeWallpaperView"]) {
                SEL s = NSSelectorFromString(selName);
                if (!wc || ![wc respondsToSelector:s]) continue;
                id wv = ((id (*)(id, SEL))[wc methodForSelector:s])(wc, s);
                if (!wv) continue;
                for (NSString *imgSelName in @[@"contentImage", @"wallpaperImage", @"image"]) {
                    SEL is = NSSelectorFromString(imgSelName);
                    if (![wv respondsToSelector:is]) continue;
                    id img = ((id (*)(id, SEL))[wv methodForSelector:is])(wv, is);
                    if ([img isKindOfClass:[UIImage class]]) {
                        return (UIImage *)img;
                    }
                }
                if ([wv isKindOfClass:[UIView class]]) {
                    UIImage *nested = [self findImageInView:(UIView *)wv depth:0];
                    if (nested) return nested;
                    UIImage *rendered = [self renderViewToThumbnail:(UIView *)wv];
                    if (rendered) return rendered;
                }
            }
        }
    } @catch (NSException *e) {}

    // 2. Fallback: read iOS cpbitmap wallpaper files via AppSupport
    @try {
        void *appSup = dlopen("/System/Library/PrivateFrameworks/AppSupport.framework/AppSupport", RTLD_LAZY);
        if (appSup) {
            typedef CFArrayRef (*CPBitmapFn)(CFDataRef, void *, int, void *);
            CPBitmapFn createImgs = (CPBitmapFn)dlsym(appSup, "CPBitmapCreateImagesFromData");
            if (createImgs) {
                for (NSString *path in @[
                    @"/var/mobile/Library/SpringBoard/HomeBackground.cpbitmap",
                    @"/var/mobile/Library/SpringBoard/LockBackground.cpbitmap"
                ]) {
                    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) continue;
                    NSData *data = [NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil];
                    if (!data.length) continue;
                    CFArrayRef arr = createImgs((__bridge CFDataRef)data, NULL, 1, NULL);
                    if (arr) {
                        CFIndex cnt = CFArrayGetCount(arr);
                        UIImage *result = nil;
                        if (cnt > 0) {
                            CGImageRef cgImg = (CGImageRef)CFArrayGetValueAtIndex(arr, 0);
                            if (cgImg) {
                                result = [UIImage imageWithCGImage:cgImg];
                            }
                        }
                        CFRelease(arr);
                        if (result) return result;
                    }
                }
            }
        }
    } @catch (NSException *e) {}

    return nil;
}

- (void)reloadFromWallpaper {
    if (self.accentPreset != 5) return;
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
    // Soft Monet-tinted near-white pill (calm like Torch, subtly reflecting chosen accent/wallpaper hue)
    CGFloat s = fmin(0.16, self.seedSaturation * 0.36);
    return [UIColor colorWithHue:self.seedHue saturation:s brightness:0.96 alpha:0.98];
}

- (UIColor *)activeTileGlyphColor:(BOOL)isDark {
    CGFloat s = fmin(0.32, self.seedSaturation * 0.70);
    return [UIColor colorWithHue:self.seedHue saturation:s brightness:0.12 alpha:1.0];
}

- (UIColor *)inactiveTileColor:(BOOL)isDark {
    CGFloat s = fmin(0.14, self.seedSaturation * 0.30);
    return isDark
        ? [UIColor colorWithHue:self.seedHue saturation:s brightness:0.12 alpha:0.92]
        : [UIColor colorWithHue:self.seedHue saturation:s brightness:0.25 alpha:0.80];
}

- (UIColor *)inactiveTileGlyphColor:(BOOL)isDark {
    return [UIColor whiteColor];
}

@end
