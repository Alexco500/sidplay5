#import <Cocoa/Cocoa.h>
#import "SPInfoView.h"
#import "SPPlaybackSession.h"


@interface SPComposerPhotoView : SPInfoView <NSURLDownloadDelegate>
{
	SPPlaybackSession* player;
	BOOL imageDownloadInProgress;
	NSURLDownload* imageDownload;
	NSString* currentImageLocation;
	
	IBOutlet NSImageView* photoView;
}

- (void) updateTuneInfo:(NSNotification *)aNotification;
- (void) updateWithComposerName:(NSString*)composer;
- (void) setImageFromPath:(NSString*)imagePath;

@end
