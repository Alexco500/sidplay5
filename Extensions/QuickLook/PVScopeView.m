//
//  PVScopeView.m
//  SIDTuneViewer
//
//  Created by Alexander Coers on 02.10.23.
//
/*
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.
 */
#import "PVScopeView.h"

@implementation PVScopeView

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];

    // Drawing code here.
    NSColor* darkColor = nil;
    NSColor* brightColor = nil;
    darkColor = [NSColor colorWithDeviceRed:0.117f green:0.117f blue:0.117f alpha:1.0f];
    brightColor = [NSColor colorWithDeviceRed:0.321f green:0.321f blue:0.321f alpha:1.0f];

    //NSFrameRect(bounds);
    NSRect bounds = self.bounds;

    CGRect contextRect;
    contextRect.origin.x = dirtyRect.origin.x;
    contextRect.origin.y = dirtyRect.origin.y;
    contextRect.size.width = dirtyRect.size.width;
    contextRect.size.height = dirtyRect.size.height;

    CGContextRef context = (CGContextRef) [NSGraphicsContext currentContext].graphicsPort;
    CGContextSetRGBFillColor(context, 0.0f, 0.0f, 0.0f, 0.6f);
    CGContextFillRect(context, contextRect);

    if (playerW == nil)
        return;
    
    short* sampleBuffer = [playerW currentAudioBuffer];
    BOOL isPlaying = [playerW isPlaying];
    unsigned int numSamples = [playerW currentNumberOfSamples];
    
    float zeroLineHeight = contextRect.size.height * 0.5f + 0.5f;
    float width = contextRect.size.width;
    float height = contextRect.size.height;
    
    if (isPlaying)
        CGContextSetRGBStrokeColor(context, 0.2f, 1.0f, 1.0f, 1.0f);
    else
    {
        float error = 0.1f * (random() & 0xffff) / 65535.0f;
        float brightness = error + 0.9f;
        
        CGContextSetRGBStrokeColor(context, 0.2f, brightness, brightness, 1.0f);
    }

    CGContextBeginPath(context);
    CGContextSetLineWidth(context, 1.2f);
    
    if (isPlaying && sampleBuffer != nil && numSamples > 0 && width > 0)
    {
        static CGPoint linePoints[2048];
        NSUInteger pointCount = MIN((NSUInteger)ceil(width), 2048U);
        float factorH = height/32767/2;
        for (NSUInteger i = 0; i < pointCount; i++)
        {
            NSUInteger sampleIndex = i * numSamples / pointCount;
            short sample = sampleBuffer[sampleIndex];
            linePoints[i].x = contextRect.origin.x + (CGFloat)i * width / pointCount + 0.5f;
            //sample buffer contains signed 16 bit samples
            // –32768 to 32767
            linePoints[i].y = zeroLineHeight + (sample * factorH);
            if (highestVal < sample)
                highestVal = sample;
        }

        CGContextAddLines(context, linePoints, pointCount);
        CGContextDrawPath(context, kCGPathStroke);
        
    }
    else
    {
        static CGPoint linePoints[2];
        linePoints[0].x = contextRect.origin.x;
        linePoints[0].y = zeroLineHeight;
        linePoints[1].x = width;
        linePoints[1].y = zeroLineHeight;

        CGContextAddLines(context, linePoints, 2);
        CGContextDrawPath(context, kCGPathFillStroke);
    }
    //draw a frame around the view
    [darkColor set];
    NSFrameRect(NSInsetRect(bounds, 1.0f, 1.0f));
    [brightColor set];

}
-(void)setPlayer:(PlayerWrapper *)player withInstance:(unsigned int)instance
{
    playerW = player;
    myInstance = instance;
    highestVal = 0;
}
@end

