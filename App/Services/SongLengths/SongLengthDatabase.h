#import <Foundation/Foundation.h>

@class SIDTuneDocument;

@interface SongLengthDatabase : NSObject
+ (SongLengthDatabase *)sharedInstance;
+ (void)setSharedInstance:(SongLengthDatabase *)database;
- (instancetype)init;
- (instancetype)initWithRootPath:(NSString *)rootPath;
- (int)secondsForDocument:(SIDTuneDocument *)document subtune:(int)subtune;
- (int)getSongLengthByPath:(NSString *)path andSubtune:(int)subtune;
- (int)getSongLengthFromBuffer:(void *)buffer withBufferLength:(int)length andSubtune:(int)subtune;
@property (nonatomic, readonly, copy) NSString *databasePath;
@end
