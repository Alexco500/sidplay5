#import "SPGradientBox.h"


@implementation SPGradientBox

// ----------------------------------------------------------------------------
- (void) drawRect:(NSRect)rect
// ----------------------------------------------------------------------------
{

    NSColor* startColor = [NSColor textBackgroundColor];
    NSColor* endColor = [NSColor colorWithCalibratedRed:
                         0.8f*[[startColor colorUsingColorSpaceName:NSCalibratedRGBColorSpace] redComponent]
                        green:0.8f*[[startColor colorUsingColorSpaceName:NSCalibratedRGBColorSpace] greenComponent]
                        blue:0.8f*[[startColor colorUsingColorSpaceName:NSCalibratedRGBColorSpace] blueComponent]
                        alpha:[[startColor colorUsingColorSpaceName:NSCalibratedRGBColorSpace] alphaComponent]];

    NSGradient* gradient = [[NSGradient alloc] initWithStartingColor:startColor endingColor:endColor];
    [gradient drawInRect:self.bounds angle:-90];
 
}

@end
