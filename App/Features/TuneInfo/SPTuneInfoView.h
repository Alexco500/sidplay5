#import <Cocoa/Cocoa.h>
#import "SPInfoView.h"
#import "SPPlaybackSession.h"

@interface SPTuneInfoView : SPInfoView
{

}

@end



@interface SPTuneInfoContentView : NSView
{
//	IBOutlet NSTableView* tuneInfoTableView;
//	NSMutableArray* tuneInfoHeaders;
//	NSMutableArray* tuneInfoStrings;
	
	SPPlaybackSession* player;
}

- (void) updateTuneInfo:(NSNotification *)aNotification;
//- (void) containerBackgroundChanged:(NSNotification *)aNotification;

@end
