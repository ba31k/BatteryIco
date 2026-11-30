TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e
include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = BatteryIcoPrefs
BatteryIcoPrefs_FILES = BIRootListController.m
BatteryIcoPrefs_INSTALL_PATH = /Library/PreferenceBundles
BatteryIcoPrefs_FRAMEWORKS = UIKit
BatteryIcoPrefs_PRIVATE_FRAMEWORKS = Preferences
BatteryIcoPrefs_CFLAGS = -fobjc-arc -Wall -Wextra -fno-ptrauth-objc-class-ro

include $(THEOS_MAKE_PATH)/bundle.mk
