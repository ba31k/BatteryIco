#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#include <spawn.h>
#include <unistd.h>

@interface PSListController (BatteryIco)
- (NSArray *)loadSpecifiersFromPlistName:(NSString *)name target:(id)target bundle:(NSBundle *)bundle;
@end

static UIColor *BITint(void) {
    return [UIColor colorWithRed:52.0 / 255 green:199.0 / 255 blue:89.0 / 255 alpha:1];
}

static UIImage *BIIcon(NSString *symbol) {
    UIImage *glyph = [UIImage systemImageNamed:symbol
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]];
    if (!glyph) return nil;
    CGSize size = CGSizeMake(29, 29);
    return [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(__unused UIGraphicsImageRendererContext *ctx) {
        [UIColor.blackColor setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height) cornerRadius:6.5] fill];
        UIImage *white = [glyph imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        CGSize g = white.size;
        [white drawInRect:CGRectMake((size.width - g.width) / 2, (size.height - g.height) / 2, g.width, g.height)];
    }];
}

@interface BIRootListController : PSListController
@end

@implementation BIRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSBundle *bundle = [NSBundle bundleForClass:self.class];
        _specifiers = [[self loadSpecifiersFromPlistName:@"Root" target:self bundle:bundle] mutableCopy];
        for (PSSpecifier *spec in _specifiers) {
            NSString *symbol = [spec propertyForKey:@"iconSymbol"];
            if (symbol) [spec setProperty:BIIcon(symbol) forKey:@"iconImage"];
            if ([[spec propertyForKey:@"footerText"] isEqual:@"version"])
                [spec setProperty:[@"BatteryIco from Island " stringByAppendingString:bundle.infoDictionary[@"CFBundleShortVersionString"] ?: @""]
                           forKey:@"footerText"];
        }
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [UISwitch appearanceWhenContainedInInstancesOfClasses:@[self.class]].onTintColor = BITint();
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 104)];
    UILabel *title = [UILabel new], *subtitle = [UILabel new];
    title.text = @"BatteryIco from Island";
    title.font = [UIFont systemFontOfSize:27 weight:UIFontWeightBold];
    subtitle.text = @"by bazik1337";
    subtitle.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    subtitle.textColor = UIColor.secondaryLabelColor;
    for (UILabel *label in @[title, subtitle]) {
        label.translatesAutoresizingMaskIntoConstraints = NO;
        [header addSubview:label];
        [label.centerXAnchor constraintEqualToAnchor:header.centerXAnchor].active = YES;
    }
    [title.topAnchor constraintEqualToAnchor:header.topAnchor constant:28].active = YES;
    [subtitle.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:4].active = YES;
    self.table.tableHeaderView = header;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [super tableView:tableView cellForRowAtIndexPath:indexPath];
    PSSpecifier *spec = [cell respondsToSelector:@selector(specifier)] ? [(id)cell specifier] : nil;
    if ([spec propertyForKey:@"action"]) cell.textLabel.textColor = UIColor.labelColor;
    return cell;
}

- (void)respring {
    for (NSString *tool in @[@"/var/jb/usr/bin/sbreload", @"/usr/bin/sbreload", @"/var/jb/usr/bin/killall", @"/usr/bin/killall"]) {
        if (access(tool.fileSystemRepresentation, X_OK) != 0) continue;
        const char *argv[] = {tool.fileSystemRepresentation, [tool hasSuffix:@"killall"] ? "SpringBoard" : NULL, NULL};
        pid_t pid;
        if (posix_spawn(&pid, argv[0], NULL, NULL, (char *const *)argv, NULL) == 0) return;
    }
}

- (void)open:(NSString *)url {
    [UIApplication.sharedApplication openURL:[NSURL URLWithString:url] options:@{} completionHandler:nil];
}

- (void)openTelegram { [self open:@"https://t.me/bazik1337"]; }
- (void)openChannel { [self open:@"https://t.me/ba31k_tweaks"]; }
- (void)openGitHub { [self open:@"https://github.com/ba31k/BatteryIco"]; }

@end
