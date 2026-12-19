#import "PixelOSRootListController.h"
#import <rootless.h>
#import <spawn.h>

static NSString *const kPixelPrefsSuite = @"com.zeroahmed.pixelos16";
static NSString *const kPixelReloadNotification = @"com.zeroahmed.pixelos16/reloadPrefs";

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

- (void)saveWallpapersToPhotos {
    NSString *dir = ROOT_PATH_NS(@"/Library/Wallpaper/PixelOS16");
    NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil];
    NSInteger count = 0;
    for (NSString *file in files) {
        if ([[file pathExtension].lowercaseString isEqualToString:@"jpg"]) {
            UIImage *img = [UIImage imageWithContentsOfFile:[dir stringByAppendingPathComponent:file]];
            if (img) {
                UIImageWriteToSavedPhotosAlbum(img, nil, NULL, NULL);
                count++;
            }
        }
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"LineageOS Wallpapers"
                                                                   message:[NSString stringWithFormat:@"Saved %ld wallpapers to Photos.", (long)count]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)respring {
    pid_t pid;
    const char *path = ROOT_PATH("/usr/bin/killall");
    const char *args[] = {"killall", "-9", "SpringBoard", NULL};
    posix_spawn(&pid, path, NULL, NULL, (char *const *)args, NULL);
}

@end
