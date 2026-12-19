THEOS_PACKAGE_SCHEME ?= rootless
TARGET := iphone:clang:16.5:14.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = PixelOS16

PixelOS16_FILES = Tweak.x HapticsManager.m MonetEngine.m
PixelOS16_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-unused-variable
PixelOS16_FRAMEWORKS = UIKit Foundation CoreGraphics AudioToolbox QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += PixelOSPrefs
include $(THEOS_MAKE_PATH)/aggregate.mk
