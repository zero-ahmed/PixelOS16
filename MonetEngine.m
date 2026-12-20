#import "MonetEngine.h"

@interface MonetEngine ()
@property (nonatomic, assign, readwrite) CGFloat seedHue;
@property (nonatomic, assign, readwrite) CGFloat seedSaturation;
@property (nonatomic, strong) UIColor *customColor;
@property (nonatomic, strong) UIColor *customSliderBgColor;
@end

static UIColor *pixelHexToUIColor(NSString *hexString) {
    if (![hexString isKindOfClass:[NSString class]] || hexString.length == 0) {
        return nil;
    }
    NSString *clean = [[hexString stringByReplacingOccurrencesOfString:@"#" withString:@""]
                       stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    unsigned int val = 0;
    if (clean.length == 6) {
        if (![[NSScanner scannerWithString:clean] scanHexInt:&val]) return nil;
        return [UIColor colorWithRed:((val >> 16) & 0xFF) / 255.0
                               green:((val >> 8) & 0xFF) / 255.0
                                blue:(val & 0xFF) / 255.0
                               alpha:1.0];
    } else if (clean.length == 8) {
        if (![[NSScanner scannerWithString:clean] scanHexInt:&val]) return nil;
        return [UIColor colorWithRed:((val >> 24) & 0xFF) / 255.0
                               green:((val >> 16) & 0xFF) / 255.0
                                blue:((val >> 8) & 0xFF) / 255.0
                               alpha:(val & 0xFF) / 255.0];
    }
    return nil;
}

@implementation MonetEngine

+ (instancetype)sharedEngine {
    static MonetEngine *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[MonetEngine alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _seedHue = 0.60;
        _seedSaturation = 0.36;
        _accentPreset = 0;
        _customAccentHex = @"#0B57D0";
        _customColor = pixelHexToUIColor(_customAccentHex);
        _useCustomSliderBg = NO;
        _customSliderBgHex = @"#1E242BE6";
        _customSliderBgColor = pixelHexToUIColor(_customSliderBgHex);
    }
    return self;
}

- (void)applyPreset:(NSInteger)preset {
    [self applyPreset:preset customHex:self.customAccentHex];
}

- (void)applyPreset:(NSInteger)preset customHex:(NSString *)hex {
    self.accentPreset = preset;
    if (hex.length > 0) {
        self.customAccentHex = hex;
        UIColor *parsed = pixelHexToUIColor(hex);
        if (parsed) {
            self.customColor = parsed;
        }
    }

    switch (preset) {
        case 0: // Pixel Blue
            self.seedHue = 0.60;
            self.seedSaturation = 0.38;
            break;
        case 1: // Lineage Teal
            self.seedHue = 0.49;
            self.seedSaturation = 0.36;
            break;
        case 2: // Sage Green
            self.seedHue = 0.36;
            self.seedSaturation = 0.28;
            break;
        case 3: // Lavender
            self.seedHue = 0.75;
            self.seedSaturation = 0.30;
            break;
        case 4: // Terracotta
            self.seedHue = 0.05;
            self.seedSaturation = 0.38;
            break;
        case 5: { // Custom Color (Spectrum / HSB)
            UIColor *c = self.customColor ?: [UIColor colorWithRed:0.043 green:0.341 blue:0.816 alpha:1.0];
            CGFloat h = 0.60, s = 0.36, b = 0.85, a = 1.0;
            if ([c getHue:&h saturation:&s brightness:&b alpha:&a]) {
                self.seedHue = h;
                self.seedSaturation = s;
            }
            break;
        }
        default:
            self.seedHue = 0.60;
            self.seedSaturation = 0.38;
            break;
    }
}

- (void)applySliderBgCustom:(BOOL)enabled hex:(NSString *)hex {
    self.useCustomSliderBg = enabled;
    if (hex.length > 0) {
        self.customSliderBgHex = hex;
        UIColor *parsed = pixelHexToUIColor(hex);
        if (parsed) {
            self.customSliderBgColor = parsed;
        }
    }
}

#pragma mark - Tonal Palette

- (UIColor *)accentPrimaryColor:(BOOL)isDark {
    if (self.accentPreset == 5 && self.customColor) {
        return self.customColor;
    }
    CGFloat s = fmax(0.18, fmin(0.42, self.seedSaturation));
    return isDark
        ? [UIColor colorWithHue:self.seedHue saturation:s brightness:0.88 alpha:0.95]
        : [UIColor colorWithHue:self.seedHue saturation:fmin(0.50, s * 1.15) brightness:0.60 alpha:0.95];
}

- (UIColor *)sliderTrackBackgroundColor:(BOOL)isDark {
    if (self.useCustomSliderBg && self.customSliderBgColor) {
        return self.customSliderBgColor;
    }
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
