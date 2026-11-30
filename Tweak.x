#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>

#define kDomain CFSTR("com.bazik1337.batteryico")
#define kChanged CFSTR("com.bazik1337.batteryico/changed")

static const CGFloat kRoundedDivisor = 3.125;

@interface _UIBatteryView : UIView
@property (nonatomic) BOOL rounded;
@property (nonatomic) long long iconSize;
@property (nonatomic) double chargePercent;
@property (nonatomic) BOOL showsPercentage;
- (void)setRounded:(BOOL)rounded iconSize:(long long)iconSize;
- (CGSize)_batterySizeForTraitCollection:(UITraitCollection *)traits;
- (CGRect)_bodyRectForTraitCollection:(UITraitCollection *)traits;
- (double)_lineWidthAndInterspaceForTraitCollection:(UITraitCollection *)traits;
@end

static BOOL gEnabled = YES;
static NSHashTable *gViews;
static char kRoundedKey;

static void track(_UIBatteryView *view, BOOL rounded) {
	if (!objc_getAssociatedObject(view, &kRoundedKey)) [gViews addObject:view];
	objc_setAssociatedObject(view, &kRoundedKey, @(rounded), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static inline BOOL shouldRound(_UIBatteryView *view) {
	return gEnabled && objc_getAssociatedObject(view, &kRoundedKey) != nil;
}

static CGFloat roundToViewScale(CGFloat value, UIView *view) {
	CGFloat scale = view.traitCollection.displayScale;
	if (scale <= 0) scale = UIScreen.mainScreen.scale;
	return round(value * scale) / scale;
}

%group iOS15
%hook _UIBatteryView
- (void)applyStyleAttributes:(id)attributes {
	track(self, NO);
	%orig;
}

- (double)_outsideCornerRadiusForTraitCollection:(UITraitCollection *)traits {
	if (!shouldRound(self)) return %orig;
	CGFloat lineWidth = [self _lineWidthAndInterspaceForTraitCollection:traits];
	return [self _bodyRectForTraitCollection:traits].size.height / kRoundedDivisor + lineWidth / 2;
}

- (void)_fillLayerFrame:(CGRect *)outFrame cornerRadius:(double *)outRadius {
	if (!shouldRound(self) || self.showsPercentage) {
		%orig;
		return;
	}

	UITraitCollection *traits = self.traitCollection;
	CGSize battery = [self _batterySizeForTraitCollection:traits];
	CGFloat inset = 2 * [self _lineWidthAndInterspaceForTraitCollection:traits];
	CGRect bounds = self.bounds;

	CGFloat x = bounds.origin.x + inset;
	CGFloat y = bounds.origin.y + inset;
	CGFloat width = self.chargePercent * (battery.width - inset - inset);
	CGFloat height = battery.height - inset - inset;
	CGFloat radius = height / kRoundedDivisor;

	if (width < 2 * radius) {
		CGFloat squeezed = width * 0.5;
		CGFloat dy = (radius - squeezed) * 0.5;
		y += dy;
		height = height - dy - dy;
		radius = squeezed;
	}

	if (outFrame) *outFrame = CGRectMake(x, y, fmax(roundToViewScale(width, self), 1), height);
	if (outRadius) *outRadius = radius;
}
%end
%end

%group iOS16
%hook _UIBatteryView
- (void)applyStyleAttributes:(id)attributes {
	track(self, NO);
	%orig;
}

- (BOOL)rounded {
	return shouldRound(self) || %orig;
}
%end
%end

%group iOS17
%hook STUIStatusBarBatteryView
- (BOOL)rounded {
	return gEnabled || %orig;
}

- (void)setRounded:(BOOL)rounded iconSize:(long long)iconSize {
	track((_UIBatteryView *)self, rounded);
	%orig(gEnabled || rounded, iconSize);
}
%end

%hook STUIStatusBarStaticBatteryView
- (BOOL)rounded {
	return gEnabled || %orig;
}

- (void)setRounded:(BOOL)rounded iconSize:(long long)iconSize {
	track((_UIBatteryView *)self, rounded);
	%orig(gEnabled || rounded, iconSize);
}
%end
%end

static void loadPrefs(void) {
	CFPreferencesAppSynchronize(kDomain);
	Boolean exists = false;
	Boolean enabled = CFPreferencesGetAppBooleanValue(CFSTR("Enabled"), kDomain, &exists);
	gEnabled = !exists || enabled;
}

static void prefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	BOOL was = gEnabled;
	loadPrefs();
	if (was == gEnabled) return;
	for (_UIBatteryView *view in gViews.allObjects) {
		if ([view respondsToSelector:@selector(setRounded:iconSize:)]) {
			[view setRounded:[objc_getAssociatedObject(view, &kRoundedKey) boolValue] iconSize:view.iconSize];
		}
		[view setNeedsLayout];
	}
}

%ctor {
	gViews = [NSHashTable weakObjectsHashTable];
	loadPrefs();
	CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, prefsChanged, kChanged, NULL, CFNotificationSuspensionBehaviorCoalesce);

	if (@available(iOS 17, *)) dlopen("/System/Library/PrivateFrameworks/SystemStatusUI.framework/SystemStatusUI", RTLD_LAZY);
	Class statusBar = objc_getClass("STUIStatusBarBatteryView");
	Class staticStatusBar = objc_getClass("STUIStatusBarStaticBatteryView");
	SEL setRoundedIconSize = @selector(setRounded:iconSize:);
	if ([statusBar instancesRespondToSelector:setRoundedIconSize] && [staticStatusBar instancesRespondToSelector:setRoundedIconSize]) {
		%init(iOS17);
		return;
	}

	Class battery = objc_getClass("_UIBatteryView");
	if (![battery instancesRespondToSelector:@selector(applyStyleAttributes:)]) return;
	if ([battery instancesRespondToSelector:@selector(rounded)]) {
		%init(iOS16);
	} else if ([battery instancesRespondToSelector:@selector(_fillLayerFrame:cornerRadius:)]) {
		%init(iOS15);
	}
}
