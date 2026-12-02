#import <Cocoa/Cocoa.h>
#import "SPInfoView.h"
#import "SPPlaybackSession.h"

@interface SPSidRegisterView : SPInfoView
{

}

@end


@interface SPSidRegisterContentView : NSView
{
	SPPlaybackSession* player;
	unsigned char* registers;
}

- (void) drawVoice:(int)voice intoContext:(CGContextRef)context atHorizontalPosition:(float)xpos andVerticalPosition:(float)ypos;


@end
