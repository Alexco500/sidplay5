#import "SPColorProvider.h"


@implementation SPColorProvider

static SPColorProvider* sharedInstance = nil;

static NSColor* sDarkBackgroundColor = nil;
static NSColor* sLightBackgroundColor = nil;

static NSArray* sDarkAltColors = nil;
static NSArray* sLightAltColors = nil;

static NSColor* sDarkHighlightCellColor = nil;
static NSColor* sLightHighlightCellColor = nil;

static NSColor* sDarkGridColor = nil;
static NSColor* sLightGridColor = nil;


// ----------------------------------------------------------------------------
+ (SPColorProvider*) sharedInstance
{
    if (sharedInstance == nil)
        sharedInstance = [[SPColorProvider alloc] init];
    
    return sharedInstance;
}

// ----------------------------------------------------------------------------
- (instancetype) init
{
    self = [super init];
    if (self != nil)
    {
        providesDarkColors = YES;
        
        sDarkBackgroundColor = [NSColor colorWithCalibratedWhite:0.137f alpha:0.95f];
        sLightBackgroundColor = [NSColor colorWithCalibratedWhite:0.749f alpha:1.0f];
        
        sDarkAltColors = @[[NSColor colorWithCalibratedWhite:0.16f alpha:0.92f], 
                           [NSColor colorWithCalibratedWhite:0.15f alpha:0.88f]];
        sLightAltColors = @[[NSColor colorWithCalibratedWhite:0.891f alpha:1.0f], 
                            [NSColor colorWithCalibratedWhite:0.856f alpha:1.0f]];
        
        sDarkHighlightCellColor = [NSColor colorWithCalibratedWhite:0.5f alpha:0.8f];
        sLightHighlightCellColor = [NSColor colorWithCalibratedWhite:0.5f alpha:1.0f];
        
        sDarkGridColor = [NSColor colorWithCalibratedWhite:0.16f alpha:0.8f];
        sLightGridColor = [NSColor colorWithCalibratedWhite:0.7f alpha:1.0f];
    }
    return self;
}

// ----------------------------------------------------------------------------
- (BOOL) providesDarkColors
{
    return providesDarkColors;
}

// ----------------------------------------------------------------------------
- (void) setProvidesDarkColors:(BOOL)darkColors
{
    providesDarkColors = darkColors;
}

// ----------------------------------------------------------------------------
- (NSColor*) backgroundColor
{
    if (providesDarkColors)
        return sDarkBackgroundColor;
    else
        return sLightBackgroundColor;
}

// ----------------------------------------------------------------------------
- (NSArray*) alternatingRowBackgroundColors
{
    if (providesDarkColors)
        return sDarkAltColors;
    else
        return sLightAltColors;
}

// ----------------------------------------------------------------------------
- (NSColor*) highlightColor
{
    if (providesDarkColors)
        return sDarkHighlightCellColor;
    else
        return sLightHighlightCellColor;
}

// ----------------------------------------------------------------------------
- (NSColor*) gridColor
{
    if (providesDarkColors)
        return sDarkGridColor;
    else
        return sLightGridColor;
}

-(NSColor*) rgbFillColor
{
    // used in tune info view
    if (providesDarkColors)
        return [NSColor colorWithRed:1.0f green:1.0f blue:1.0f alpha:1.0f];
    else
        return [NSColor colorWithRed:0.0f green:0.0f blue:0.0f alpha:1.0f];
}
-(NSColor*) rgbStrokeColor
{
    // used in tune info view
    if (providesDarkColors)
        return [NSColor colorWithRed:1.0f green:1.0f blue:1.0f alpha:1.0f];
    else
        return [NSColor colorWithRed:0.0f green:0.0f blue:0.0f alpha:1.0f];
}
@end
