//
//  NSImage+FlipImage.m
//  SIDPLAY
//
//  Created by Alexander Coers on 04.12.24.
//

#import "NSImage+FlipImage.h"
#include <math.h>

@implementation NSImage (FlipImage)

- (NSImage *)flipImageVertical
{
    // flip image, replaces [image setFlipped:]
    NSSize size = self.size;
    if (!isfinite(size.width) || !isfinite(size.height) || size.width <= 0.0 || size.height <= 0.0) {
        return self;
    }
    NSImage* flippedImage = [[NSImage alloc] initWithSize:size];
    [flippedImage lockFocus];
    [[NSGraphicsContext currentContext] setImageInterpolation:NSImageInterpolationHigh];

    NSAffineTransform *flipTransform = [NSAffineTransform transform];
    //NSAffineTransformStruct flip = {-1.0, 0.0, 0.0, 1.0, [oldImage size].width, 0.0 }; // horizontal flip
    NSAffineTransformStruct flip = {1.0, 0.0, 0.0, -1.0, 0.0, [self size].height}; // vertical flip
    [flipTransform translateXBy:[self size].width yBy:[self size].height];
    [flipTransform setTransformStruct:flip];
    [flipTransform concat];
    [self drawAtPoint:NSZeroPoint fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
    [flippedImage unlockFocus];
    return flippedImage;
}
@end
