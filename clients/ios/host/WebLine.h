// The connection on which the server tells about changes, on a thread of its own.
#import <Foundation/Foundation.h>

@interface WebLine : NSObject
/// The line of this thread, or nil on every other thread.
@property(class, nonatomic, readonly) WebLine *current;
/// Connects, and connects again a few seconds after the connection is lost. `heard` gets what Blood made of each piece
/// of news, on the main thread.
- (instancetype)initWithServer:(NSData *)server token:(NSData *)token heard:(void (^)(uint64_t news))heard;
/// Ends the connection. `heard` isn't called any more. Call this on the main thread.
- (void)close;
/// `close` cancels this request too.
- (void)follow:(NSURLSessionTask *)task;
/// Passes on a piece of news. Returns NO once the line is closed.
- (BOOL)tell:(uint64_t)news;
@end
