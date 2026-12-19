TARGET := iphone:clang:16.5:14.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = PixelOSPrefs

PixelOSPrefs_FILES = PixelOSRootListController.m
PixelOSPrefs_FRAMEWORKS = UIKit Foundation
PixelOSPrefs_PRIVATE_FRAMEWORKS = Preferences
PixelOSPrefs_INSTALL_PATH = /Library/PreferenceBundles
PixelOSPrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
