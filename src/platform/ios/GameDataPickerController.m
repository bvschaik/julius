#import "GameDataPickerController.h"

#import "ios.h"
#import "platform/screen.h"
#import "SDL.h"
#import "SDL_system.h"
#import "SDL_syswm.h"
#import "SDL_video.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface GameDataPickerController ()
@property NSURL *url;
@property UIWindow *window;
@property UIDocumentPickerViewController *picker;
@end

@implementation GameDataPickerController

- (instancetype)initWithWindow:(UIWindow *)window {
    self = [super init];
    if (self) {
        self.window = window;
    }
    return self;
}

- (void)showInstructions {
   UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Game Data Required"
                                   message:@"Julius cannot continue without game data. Please select a valid C3 Game Data folder."
                                   preferredStyle:UIAlertControllerStyleAlert];
     
    UIAlertAction* defaultAction = [UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault
                                                          handler:^(UIAlertAction * action) {
        [self showDocumentPicker];
    }];
    
    [alert addAction:defaultAction];
    [self.window.rootViewController presentViewController:alert animated:YES completion:nil];
}

- (void)showDocumentPicker {
    self.picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes: @[UTTypeFolder]];
    self.picker.delegate = self;

    [self.window.rootViewController presentViewController:self.picker animated:YES completion:nil];
}

#pragma mark - UIDocumentPickerDelegate methods
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    
    NSURL *importDirectory = urls.firstObject;
    if (!importDirectory) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showInstructions];
        });
        return;
    }

    BOOL accessing = [importDirectory startAccessingSecurityScopedResource];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSURL *documentsDirectory = [[fm URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] lastObject];
    NSURL *gameDataDirectory = [documentsDirectory URLByAppendingPathComponent:@"C3" isDirectory:YES];

    NSString *resolvedImport = importDirectory.URLByResolvingSymlinksInPath.path.stringByStandardizingPath;
    NSString *resolvedDocs = documentsDirectory.URLByResolvingSymlinksInPath.path.stringByStandardizingPath;
    NSString *resolvedC3 = gameDataDirectory.URLByResolvingSymlinksInPath.path.stringByStandardizingPath;

    NSURL *chosenDirectory = gameDataDirectory;
    NSError *error = nil;
    BOOL success = YES;

    @try {
        if ([resolvedImport isEqualToString:resolvedDocs] || [resolvedImport isEqualToString:resolvedC3]) {
            // Avoid copying Julius's own Documents (or Documents/C3) folder into itself.
            chosenDirectory = importDirectory;
        } else {
            if ([fm fileExistsAtPath:gameDataDirectory.path]) {
                [fm removeItemAtURL:gameDataDirectory error:&error];
            }
            if (!error) {
                success = [fm copyItemAtURL:importDirectory toURL:gameDataDirectory error:&error];
            } else {
                success = NO;
            }
        }
    } @finally {
        if (accessing) {
            [importDirectory stopAccessingSecurityScopedResource];
        }
    }

    if (success) {
        NSLog(@"Using game data directory: %@", chosenDirectory);
        char path[1024];
        [chosenDirectory.path getFileSystemRepresentation:path maxLength:sizeof(path)];
        c3_path_chosen(path);
    } else {
        NSLog(@"Error copying data files: %@", error);
        dispatch_async(dispatch_get_main_queue(), ^{
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Error"
                                           message:[NSString stringWithFormat:@"Could not copy data files.\nReason: %@", error.localizedDescription ?: error]
                                           preferredStyle:UIAlertControllerStyleAlert];

            UIAlertAction *defaultAction = [UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault
                                                                  handler:^(UIAlertAction *action) {
                [self showInstructions];
            }];

            [alert addAction:defaultAction];
            [self.window.rootViewController presentViewController:alert animated:YES completion:nil];
        });
    }
}

- (void) documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self showInstructions];
    });
}

@end

