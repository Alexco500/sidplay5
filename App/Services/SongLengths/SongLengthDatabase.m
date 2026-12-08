#import "SongLengthDatabase.h"
@import SIDPlayer;
#import <dispatch/dispatch.h>
#include <math.h>

static SongLengthDatabase *sharedDatabase;

@implementation SongLengthDatabase {
    SIDSongLengthDatabase *_database;
}
- (instancetype)init { return [super init]; }
+ (SongLengthDatabase *)sharedInstance
{
    static SongLengthDatabase *embeddedOnly;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ embeddedOnly = [SongLengthDatabase new]; });
    return sharedDatabase ?: embeddedOnly;
}
+ (void)setSharedInstance:(SongLengthDatabase *)database { sharedDatabase = database; }

- (instancetype)initWithRootPath:(NSString *)rootPath
{
    self = [super init];
    if (self) {
        if (!rootPath.length) return nil;
        NSURL *root = [NSURL fileURLWithPath:rootPath isDirectory:YES];
        for (NSString *name in @[@"Songlengths.md5", @"Songlengths.txt"]) {
            NSURL *url = [[root URLByAppendingPathComponent:@"DOCUMENTS"] URLByAppendingPathComponent:name];
            _database = [[SIDSongLengthDatabase alloc] initWithURL:url
                                                   legacyFormat:[name.pathExtension isEqualToString:@"txt"]
                                                          error:NULL];
            if (_database) {
                _databasePath = url.path;
                break;
            }
        }
        if (!_database) return nil;
    }
    return self;
}

- (int)secondsForDocument:(SIDTuneDocument *)document subtune:(int)subtune
{
    if (!document || subtune < 0) return 0;
    NSInteger milliseconds = [document embeddedSongLengthInMillisecondsForSubtune:subtune];
    if (milliseconds == 0) {
        milliseconds = [_database lengthInMillisecondsForDocument:document subtune:subtune error:NULL];
    }
    return milliseconds > 0 ? MAX(1, (int)lround(milliseconds / 1000.0)) : 0;
}
- (int)getSongLengthByPath:(NSString *)path andSubtune:(int)subtune
{
    if (!path.length) return 0;
    SIDTuneDocument *document = [[SIDTuneDocument alloc] initWithURL:[NSURL fileURLWithPath:path] error:NULL];
    return [self secondsForDocument:document subtune:subtune];
}
- (int)getSongLengthFromBuffer:(void *)buffer withBufferLength:(int)length andSubtune:(int)subtune
{
    if (!buffer || length <= 0) return 0;
    SIDTuneDocument *document = [[SIDTuneDocument alloc] initWithData:[NSData dataWithBytes:buffer length:length] error:NULL];
    return [self secondsForDocument:document subtune:subtune];
}
@end
