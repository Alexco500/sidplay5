#import "SPApplicationStorageController.h"


@implementation SPApplicationStorageController

static NSString* sApplicationSupportPath = nil;
static NSString* sComposerPhotoPath = nil;
static NSString* sPlaylistPath = nil;


// ----------------------------------------------------------------------------
+ (NSString*) applicationSupportPath
{
    if (sApplicationSupportPath == nil)
    {
        NSError *error;
        NSFileManager *manager = [NSFileManager defaultManager];
        NSURL *applicationSupport = [manager URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask appropriateForURL:nil create:false error:&error];
        if (!error)
        {
            NSURL *folder = [applicationSupport URLByAppendingPathComponent:@"SIDPLAY"];
            sApplicationSupportPath = [NSString stringWithString:[folder path]];
            BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:sApplicationSupportPath];
            if (!exists)
                [[NSFileManager defaultManager] createDirectoryAtPath:sApplicationSupportPath withIntermediateDirectories:YES attributes:nil error:NULL];
        }
    }
    
    return sApplicationSupportPath;
}


// ----------------------------------------------------------------------------
+ (NSString*) composerPhotoPath
{
    if (sComposerPhotoPath == nil)
    {
        sComposerPhotoPath = [[SPApplicationStorageController applicationSupportPath] stringByAppendingPathComponent:@"Photos"];
        
        BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:sComposerPhotoPath];
        if (!exists)
            [[NSFileManager defaultManager] createDirectoryAtPath:sComposerPhotoPath withIntermediateDirectories:YES attributes:nil error:NULL];
    }
    
    return sComposerPhotoPath;
}

// ----------------------------------------------------------------------------
+ (NSString*) playlistPath
{
    if (sPlaylistPath == nil)
    {
        sPlaylistPath = [[SPApplicationStorageController applicationSupportPath] stringByAppendingPathComponent:@"Playlists"];
        
        BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:sPlaylistPath];
        if (!exists)
            [[NSFileManager defaultManager] createDirectoryAtPath:sPlaylistPath withIntermediateDirectories:YES attributes:nil error:NULL];
    }
    
    return sPlaylistPath;
}

// ----------------------------------------------------------------------------



@end
