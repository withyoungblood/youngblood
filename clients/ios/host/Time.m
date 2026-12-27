// The phone's time zone, for the times on the page. shell.blood declares the function.
#import <Foundation/Foundation.h>

// Pairs of a moment and the seconds that local time is ahead of UTC from then on. Before the first, its offset counts.
// Returns how many numbers there are, and writes them if they fit.
uint64_t youngblood_zone_changes(int64_t *out, size_t length) {
    @autoreleasepool {
        [NSTimeZone resetSystemTimeZone]; // it can be from before the phone moved
        NSTimeZone *zone = NSTimeZone.systemTimeZone;
        NSDate *at = [NSDate dateWithTimeIntervalSince1970:0];
        NSDate *end = [NSDate dateWithTimeIntervalSinceNow:30 * 366 * 86400.0];
        NSMutableArray<NSNumber *> *numbers = [NSMutableArray new];
        while (at && [at compare:end] == NSOrderedAscending) {
            [numbers addObject:@((int64_t)at.timeIntervalSince1970)];
            [numbers addObject:@((int64_t)[zone secondsFromGMTForDate:at])];
            NSDate *next = [zone nextDaylightSavingTimeTransitionAfterDate:at];
            at = next && [next compare:at] == NSOrderedDescending ? next : nil;
        }
        if (numbers.count <= length) for (NSUInteger i = 0; i < numbers.count; i++) out[i] = numbers[i].longLongValue;
        return numbers.count;
    }
}
