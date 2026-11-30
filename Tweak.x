#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static const CGFloat kRoundedDivisor = 3.125;

@interface _UIBatteryView : UIView
@property (nonatomic) BOOL rounded;
@property (nonatomic) double chargePercent;
@property (nonatomic) BOOL showsPercentage;
- (CGSize)_batterySizeForTraitCollection:(UITraitCollection *)traits;
- (CGRect)_bodyRectForTraitCollection:(UITraitCollection *)traits;
- (double)_lineWidthAndInterspaceForTraitCollection:(UITraitCollection *)traits;
@end

static char kRoundedKey;
static inline BOOL isRounded(id view) { return objc_getAssociatedObject(view, &kRoundedKey) != nil; }

static CGFloat roundToViewScale(CGFloat value, UIView *view) {
	CGFloat scale = view.traitCollection.displayScale;
	if (scale <= 0) scale = UIScreen.mainScreen.scale;
	return round(value * scale) / scale;
}

%group iOS15
%hook _UIBatteryView
- (void)applyStyleAttributes:(id)attributes {
	if (!isRounded(self)) objc_setAssociatedObject(self, &kRoundedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	%orig;
}

- (double)_outsideCornerRadiusForTraitCollection:(UITraitCollection *)traits {
	if (!isRounded(self)) return %orig;
	CGFloat lineWidth = [self _lineWidthAndInterspaceForTraitCollection:traits];
	return [self _bodyRectForTraitCollection:traits].size.height / kRoundedDivisor + lineWidth / 2;
}

- (void)_fillLayerFrame:(CGRect *)outFrame cornerRadius:(double *)outRadius {
	if (!isRounded(self) || self.showsPercentage) {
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
	if (!isRounded(self)) objc_setAssociatedObject(self, &kRoundedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	%orig;
}

- (BOOL)rounded {
	return isRounded(self) || %orig;
}
%end
%end

%group iOS17
%hook STUIStatusBarBatteryView
- (BOOL)rounded {
	return YES;
}

- (void)setRounded:(BOOL)rounded iconSize:(long long)iconSize {
	%orig(YES, iconSize);
}
%end

%hook STUIStatusBarStaticBatteryView
- (BOOL)rounded {
	return YES;
}

- (void)setRounded:(BOOL)rounded iconSize:(long long)iconSize {
	%orig(YES, iconSize);
}
%end
%end

%ctor {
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
