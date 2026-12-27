#import "WebLine.h"
#import "BloodApp.h"

static NSString *const lineKey = @"youngblood.line";
static const NSTimeInterval reconnectAfter = 5;

@implementation WebLine {
    NSData *_server, *_token;
    void (^_heard)(uint64_t);
    NSCondition *_changed; // guards the two below
    BOOL _isClosed;
    NSURLSessionTask *_task;
}

+ (WebLine *)current { return NSThread.currentThread.threadDictionary[lineKey]; }

- (instancetype)initWithServer:(NSData *)server token:(NSData *)token heard:(void (^)(uint64_t))heard {
    if ((self = [super init])) {
        _server = server;
        _token = token;
        _heard = heard;
        _changed = [NSCondition new];
        NSThread *thread = [[NSThread alloc] initWithTarget:self selector:@selector(run) object:nil];
        thread.name = @"Live updates";
        thread.qualityOfService = NSQualityOfServiceUtility;
        [thread start];
    }
    return self;
}

- (void)run {
    NSThread.currentThread.threadDictionary[lineKey] = self;
    if (blood_thread_enter() != 0) stop("Blood can't run on this thread");
    BOOL goesOn = YES;
    while (goesOn) {
        @autoreleasepool {
            goesOn = youngblood_listen(_server.bytes, _server.length, _token.bytes, _token.length);
            if (blood_last_trap_code()) stop(blood_last_trap_msg());
            goesOn = goesOn && [self waitToConnect];
        }
    }
    blood_thread_leave();
    [NSThread.currentThread.threadDictionary removeObjectForKey:lineKey];
}

// Returns NO if the line was closed.
- (BOOL)waitToConnect {
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:reconnectAfter];
    [_changed lock];
    while (!_isClosed && [_changed waitUntilDate:end]) {}
    BOOL isClosed = _isClosed;
    [_changed unlock];
    return !isClosed;
}

- (void)follow:(NSURLSessionTask *)task {
    [_changed lock];
    _task = task;
    BOOL isClosed = _isClosed;
    [_changed unlock];
    if (isClosed) [task cancel];
}

- (void)close {
    [_changed lock];
    _isClosed = YES;
    NSURLSessionTask *task = _task;
    [_changed broadcast];
    [_changed unlock];
    [task cancel];
}

- (BOOL)isClosed {
    [_changed lock];
    BOOL isClosed = _isClosed;
    [_changed unlock];
    return isClosed;
}

- (BOOL)tell:(uint64_t)news {
    if (self.isClosed) return NO;
    dispatch_async(dispatch_get_main_queue(), ^{ if (!self.isClosed) self->_heard(news); });
    return YES;
}
@end

// Blood calls this for each piece of news, on the line's own thread.
bool youngblood_hear(uint64_t news) { return [WebLine.current tell:news]; }
