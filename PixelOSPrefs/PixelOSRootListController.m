#import "PixelOSRootListController.h"
#import <rootless.h>
#import <spawn.h>

static NSString *const kPixelPrefsSuite = @"com.zeroahmed.pixelos16";
static NSString *const kPixelReloadNotification = @"com.zeroahmed.pixelos16/reloadPrefs";

@interface PixelOSRootListController () <UIColorPickerViewControllerDelegate>
@property (nonatomic, assign) NSInteger activePickerTarget; // 0 = accent, 1 = slider bg
@end

@implementation PixelOSRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    UIBarButtonItem *respringBtn = [[UIBarButtonItem alloc] initWithTitle:@"Respring"
                                                                    style:UIBarButtonItemStylePlain
                                                                   target:self
                                                                   action:@selector(respring)];
    self.navigationItem.rightBarButtonItem = respringBtn;
}

- (UIColor *)pixel_colorFromHex:(NSString *)hex fallback:(UIColor *)fallback {
    if (![hex isKindOfClass:[NSString class]] || hex.length == 0) return fallback;
    NSString *clean = [hex stringByReplacingOccurrencesOfString:@"#" withString:@""];
    unsigned int val = 0;
    if (clean.length == 6 && [[NSScanner scannerWithString:clean] scanHexInt:&val]) {
        return [UIColor colorWithRed:((val >> 16) & 0xFF) / 255.0
                               green:((val >> 8) & 0xFF) / 255.0
                                blue:(val & 0xFF) / 255.0
                               alpha:1.0];
    } else if (clean.length == 8 && [[NSScanner scannerWithString:clean] scanHexInt:&val]) {
        return [UIColor colorWithRed:((val >> 24) & 0xFF) / 255.0
                               green:((val >> 16) & 0xFF) / 255.0
                                blue:((val >> 8) & 0xFF) / 255.0
                               alpha:(val & 0xFF) / 255.0];
    }
    return fallback;
}

- (void)pickCustomColor {
    if (@available(iOS 14.0, *)) {
        self.activePickerTarget = 0;
        UIColorPickerViewController *picker = [[UIColorPickerViewController alloc] init];
        picker.delegate = self;
        picker.supportsAlpha = NO;
        NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kPixelPrefsSuite];
        NSString *hex = [prefs stringForKey:@"customAccentHex"] ?: @"#0B57D0";
        picker.selectedColor = [self pixel_colorFromHex:hex fallback:[UIColor systemBlueColor]];
        [self presentViewController:picker animated:YES completion:nil];
    }
}

- (void)pickSliderBgColor {
    if (@available(iOS 14.0, *)) {
        self.activePickerTarget = 1;
        UIColorPickerViewController *picker = [[UIColorPickerViewController alloc] init];
        picker.delegate = self;
        picker.supportsAlpha = YES;
        NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kPixelPrefsSuite];
        NSString *hex = [prefs stringForKey:@"customSliderBgHex"] ?: @"#1E242BE6";
        picker.selectedColor = [self pixel_colorFromHex:hex fallback:[UIColor colorWithWhite:0.15 alpha:0.9]];
        [self presentViewController:picker animated:YES completion:nil];
    }
}

- (void)colorPickerViewControllerDidSelectColor:(UIColorPickerViewController *)viewController API_AVAILABLE(ios(14.0)) {
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [viewController.selectedColor getRed:&r green:&g blue:&b alpha:&a];
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kPixelPrefsSuite];
    if (self.activePickerTarget == 1) {
        NSString *hex = [NSString stringWithFormat:@"#%02X%02X%02X%02X",
                         (int)round(r * 255.0), (int)round(g * 255.0), (int)round(b * 255.0), (int)round(a * 255.0)];
        [prefs setObject:hex forKey:@"customSliderBgHex"];
        [prefs setBool:YES forKey:@"useCustomSliderBg"];
    } else {
        NSString *hex = [NSString stringWithFormat:@"#%02X%02X%02X",
                         (int)round(r * 255.0), (int)round(g * 255.0), (int)round(b * 255.0)];
        [prefs setObject:hex forKey:@"customAccentHex"];
        [prefs setInteger:5 forKey:@"accentPreset"];
    }
    [prefs synchronize];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kPixelReloadNotification,
                                         NULL, NULL, YES);
    [self reloadSpecifiers];
}

- (void)applySnowBoardTheme {
    NSUserDefaults *sbDefaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.spark.snowboard"];
    NSMutableArray *themes = [[sbDefaults arrayForKey:@"EnabledThemes"] mutableCopy] ?: [NSMutableArray array];
    if (![themes containsObject:@"PixelOS16.theme"]) {
        [themes insertObject:@"PixelOS16.theme" atIndex:0];
        [sbDefaults setObject:themes forKey:@"EnabledThemes"];
        [sbDefaults synchronize];
    }
    [self respring];
}

- (void)resetSettings {
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:kPixelPrefsSuite];
    [prefs removePersistentDomainForName:kPixelPrefsSuite];
    [prefs synchronize];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kPixelReloadNotification,
                                         NULL, NULL, YES);
    [self reloadSpecifiers];
}

- (void)respring {
    pid_t pid;
    const char *path = ROOT_PATH("/usr/bin/killall");
    const char *args[] = {"killall", "-9", "SpringBoard", NULL};
    posix_spawn(&pid, path, NULL, NULL, (char *const *)args, NULL);
}

@end
