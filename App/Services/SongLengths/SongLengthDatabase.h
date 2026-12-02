#import <Foundation/Foundation.h>

@interface SongLengthDatabase : NSObject
+ (SongLengthDatabase *)sharedInstance;
+ (void)setSharedInstance:(SongLengthDatabase *)database;
- (instancetype)init;
- (instancetype)initWithRootPath:(NSString *)rootPath;
- (int)getSongLengthByPath:(NSString *)path andSubtune:(int)subtune;
- (int)getSongLengthFromBuffer:(void *)buffer withBufferLength:(int)length andSubtune:(int)subtune;
@property (nonatomic, readonly, copy) NSString *databasePath;
@end
