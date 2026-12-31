ARCHS = arm64
TARGET := iphone:clang:latest:14.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = HeuKey
HeuKey_FILES = Tweak.mm
HeuKey_FRAMEWORKS = UIKit Foundation
HeuKey_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
HeuKey_USE_SUBSTRATE = 0

include $(THEOS_MAKE_PATH)/tweak.mk
