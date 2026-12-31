#import "ios.h"

#import "GameDataPickerController.h"
#import "SDL.h"
#import "SDL_messagebox.h"
#import "SDL_system.h"
#import "SDL_syswm.h"
#import "SDL_video.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#import <objc/runtime.h>

#define GAME_PATH_MAX 1024
static int has_directory;
static char path[GAME_PATH_MAX];
static UIWindow *window = nil;
static GameDataPickerController *pickerController = nil;

@interface JuliusSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (strong, nonatomic) UIWindow *window;
@end

static JuliusSceneDelegate *g_activeSceneDelegate = nil;
static UIWindowScene *g_activeWindowScene = nil;
static UIWindow *g_sdlUIWindow = nil;

static UIWindowScene *find_active_window_scene(void) {
    if (g_activeWindowScene) {
        return g_activeWindowScene;
    }
    UIWindowScene *fallback = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            if (ws.activationState == UISceneActivationStateForegroundActive) {
                return ws;
            }
            if (!fallback) {
                fallback = ws;
            }
        }
    }
    return fallback;
}

void c3_path_chosen(char *new_path) {
    snprintf(path, GAME_PATH_MAX, "%s", new_path);
    has_directory = 1;
}

static BOOL dir_has_c3_data(NSURL *dir) {
    NSArray<NSString *> *contents = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir.path error:nil];
    for (NSString *name in contents) {
        NSString *lower = name.lowercaseString;
        if ([lower isEqualToString:@"c3.eng"] || [lower isEqualToString:@"c3_mm.eng"]) {
            return YES;
        }
    }
    return NO;
}

const char *ios_get_base_path(void) {
    NSURL *documentsDirectory = [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] lastObject];
    NSURL *c3Directory = [documentsDirectory URLByAppendingPathComponent:@"C3" isDirectory:YES];
    
    if (dir_has_c3_data(c3Directory)) {
        [c3Directory.path getFileSystemRepresentation:path maxLength:GAME_PATH_MAX];
    } else {
        [documentsDirectory.path getFileSystemRepresentation:path maxLength:GAME_PATH_MAX];
    }
    
    return path;
}

const char *ios_show_c3_path_dialog(int again)
{
    if (again) {
        // Remove invalid copied C3 directory if the previous selection copied into Documents/C3
        NSURL *documentsDirectory = [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] lastObject];
        NSURL *c3Directory = [documentsDirectory URLByAppendingPathComponent:@"C3" isDirectory:YES];
        NSString *prevPath = [NSString stringWithUTF8String:path];
        if (prevPath.length > 0 && [prevPath.stringByStandardizingPath isEqualToString:c3Directory.path.stringByStandardizingPath]) {
            [[NSFileManager defaultManager] removeItemAtURL:c3Directory error:nil];
        }
    }

    has_directory = 0;
    path[0] = '\0';

    // Wait for UIKit to connect the UIWindowScene before creating the dialog window.
    // On cold launch, SDL_main's postFinishLaunch can run before scene:willConnectToSession:.
    UIWindowScene *activeScene = find_active_window_scene();
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:5.0];
    while (!activeScene && [deadline timeIntervalSinceNow] > 0) {
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        activeScene = find_active_window_scene();
    }

    if (window == nil) {
        if (activeScene) {
            window = [[UIWindow alloc] initWithWindowScene:activeScene];
            window.frame = activeScene.coordinateSpace.bounds;
        } else {
            window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        }
        window.rootViewController = [UIViewController new];
        window.windowLevel = UIWindowLevelAlert;
    } else if (activeScene && window.windowScene != activeScene) {
        window.windowScene = activeScene;
        window.frame = activeScene.coordinateSpace.bounds;
    }

    window.hidden = NO;
    if (g_activeSceneDelegate && !g_sdlUIWindow) {
        g_activeSceneDelegate.window = window;
    }
    [window makeKeyAndVisible];
    
    pickerController = [[GameDataPickerController alloc] initWithWindow: window];
    if (again) {
        [pickerController showDocumentPicker];
    } else {
        [pickerController showInstructions];
    }
    
    while (!has_directory) {
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
    }

    if (window) {
        window.hidden = YES;
        if (g_activeSceneDelegate && g_activeSceneDelegate.window == window) {
            g_activeSceneDelegate.window = nil;
        }
    }
    pickerController = nil;
    
    return path;
}

@implementation JuliusSceneDelegate

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if ([scene isKindOfClass:[UIWindowScene class]]) {
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        g_activeWindowScene = windowScene;
        g_activeSceneDelegate = self;
        NSLog(@"[JULIUS] JuliusSceneDelegate willConnectToSession: %@", g_activeWindowScene);

        UIWindow *targetWindow = g_sdlUIWindow ? g_sdlUIWindow : ((window && !window.hidden) ? window : nil);
        if (targetWindow) {
            NSLog(@"[JULIUS] Attaching saved window %p to windowScene %p", targetWindow, g_activeWindowScene);
            targetWindow.windowScene = g_activeWindowScene;
            targetWindow.frame = g_activeWindowScene.coordinateSpace.bounds;
            self.window = targetWindow;
            [targetWindow makeKeyAndVisible];
            if (targetWindow.rootViewController) {
                [targetWindow.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
            }
        }
    }
}

- (void)sceneDidBecomeActive:(UIScene *)scene {
    if ([scene isKindOfClass:[UIWindowScene class]]) {
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        g_activeWindowScene = windowScene;
        g_activeSceneDelegate = self;
        UIWindow *targetWindow = g_sdlUIWindow ? g_sdlUIWindow : ((window && !window.hidden) ? window : nil);
        if (targetWindow) {
            if (targetWindow.windowScene == nil) {
                NSLog(@"[JULIUS] sceneDidBecomeActive attaching window %p to windowScene %p", targetWindow, g_activeWindowScene);
                targetWindow.windowScene = g_activeWindowScene;
            }
            targetWindow.frame = g_activeWindowScene.coordinateSpace.bounds;
            self.window = targetWindow;
            [targetWindow makeKeyAndVisible];
            if (targetWindow.rootViewController) {
                [targetWindow.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
            }
        }
    }
}

@end

@interface SDLUIKitDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation SDLUIKitDelegate (JuliusSceneSupport)

- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)connectingSceneSession options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *config = [[UISceneConfiguration alloc] initWithName:@"Default Configuration" sessionRole:connectingSceneSession.role];
    config.delegateClass = [JuliusSceneDelegate class];
    return config;
}

- (UIInterfaceOrientationMask)application:(UIApplication *)application supportedInterfaceOrientationsForWindow:(UIWindow *)window {
    if ([UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad) {
        return UIInterfaceOrientationMaskAll;
    }
    return UIInterfaceOrientationMaskLandscape;
}

@end

static BOOL g_isInSceneInit = NO;

@interface UIWindow (JuliusSceneFix)
@end

@implementation UIWindow (JuliusSceneFix)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class class = [UIWindow class];

        SEL origInitWithFrame = @selector(initWithFrame:);
        SEL swizInitWithFrame = @selector(julius_initWithFrame:);
        Method m1 = class_getInstanceMethod(class, origInitWithFrame);
        Method m2 = class_getInstanceMethod(class, swizInitWithFrame);
        method_exchangeImplementations(m1, m2);

        SEL origMakeKey = @selector(makeKeyAndVisible);
        SEL swizMakeKey = @selector(julius_makeKeyAndVisible);
        Method m3 = class_getInstanceMethod(class, origMakeKey);
        Method m4 = class_getInstanceMethod(class, swizMakeKey);
        method_exchangeImplementations(m3, m4);
    });
}

- (instancetype)julius_initWithFrame:(CGRect)frame {
    if (g_activeWindowScene && !g_isInSceneInit) {
        g_isInSceneInit = YES;
        NSLog(@"[JULIUS] Initializing UIWindow with windowScene for frame: %@", NSStringFromCGRect(frame));
        self = [self initWithWindowScene:g_activeWindowScene];
        g_isInSceneInit = NO;
        if (self) {
            CGRect bounds = g_activeWindowScene.coordinateSpace.bounds;
            if (bounds.size.width > 0 && bounds.size.height > 0) {
                self.frame = bounds;
            } else {
                self.frame = frame;
            }
        }
        return self;
    }
    return [self julius_initWithFrame:frame];
}

- (void)julius_makeKeyAndVisible {
    if (self.windowScene == nil && g_activeWindowScene != nil) {
        NSLog(@"[JULIUS] Attaching windowScene to window in makeKeyAndVisible: %@", self);
        self.windowScene = g_activeWindowScene;
    }
    if (g_activeSceneDelegate && g_activeSceneDelegate.window == nil) {
        g_activeSceneDelegate.window = self;
    }
    [self julius_makeKeyAndVisible];
}

@end

void ios_attach_window_to_scene(SDL_Window *sdlWindow) {
    if (!sdlWindow) return;
    SDL_SysWMinfo wmInfo;
    SDL_VERSION(&wmInfo.version);
    if (SDL_GetWindowWMInfo(sdlWindow, &wmInfo)) {
        UIWindow *uiwin = wmInfo.info.uikit.window;
        if (uiwin) {
            g_sdlUIWindow = uiwin;
            if (!g_activeWindowScene) {
                for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
                    if ([scene isKindOfClass:[UIWindowScene class]]) {
                        g_activeWindowScene = (UIWindowScene *)scene;
                        break;
                    }
                }
            }
            NSLog(@"[JULIUS] ios_attach_window_to_scene: uiwin=%p, scene=%p", uiwin, g_activeWindowScene);
            if (g_activeWindowScene) {
                uiwin.windowScene = g_activeWindowScene;
                uiwin.frame = g_activeWindowScene.coordinateSpace.bounds;
            }
            if (g_activeSceneDelegate) {
                g_activeSceneDelegate.window = uiwin;
            }
            [uiwin makeKeyAndVisible];
            if (uiwin.rootViewController) {
                [uiwin.rootViewController setNeedsUpdateOfSupportedInterfaceOrientations];
                [uiwin.rootViewController.view setNeedsLayout];
                [uiwin.rootViewController.view layoutIfNeeded];
            }
            NSLog(@"[JULIUS] Attached! isKeyWindow=%d, isHidden=%d, bounds=%@", uiwin.isKeyWindow, uiwin.isHidden, NSStringFromCGRect(uiwin.bounds));
        }
    }
}


