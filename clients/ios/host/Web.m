// Sends the app's requests through NSURLSession, which checks certificates the way iOS does.
// The client package declares these functions, and calls them on the thread that waits for the answer. An answer can be
// read while it arrives, because the one with live updates has no end.
#import "WebLine.h"

// The server sends something every 20 seconds, even without news.
static const NSTimeInterval silence = 50;

@interface WebAnswer : NSObject
@property(nonatomic) NSURLSessionDataTask *task;
/// The rest is guarded by `changed`, which is signaled when any of it changes.
@property(nonatomic) NSCondition *changed;
@property(nonatomic) NSMutableData *body;
@property(nonatomic) NSInteger status;
@property(nonatomic) BOOL isDone;
@end

@implementation WebAnswer
- (instancetype)init {
    if ((self = [super init])) { _changed = [NSCondition new]; _body = [NSMutableData new]; }
    return self;
}

// Waits until something arrived or nothing more can. Call it with `changed` locked. Returns NO if it took too long.
- (BOOL)waitForStatus:(BOOL)forStatus atMost:(NSTimeInterval)seconds {
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (!_isDone && (forStatus ? !_status : !_body.length)) {
        if (![_changed waitUntilDate:end]) return NO;
    }
    return YES;
}
@end

// The answers on their way, by the number of their task. Guarded by @synchronized.
static NSMutableDictionary<NSNumber *, WebAnswer *> *answers(void) {
    static NSMutableDictionary *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [NSMutableDictionary dictionary]; });
    return shared;
}

static WebAnswer *answerTo(uint32_t id) {
    @synchronized(answers()) { return answers()[@(id)]; }
}

@interface WebDelegate : NSObject <NSURLSessionDataDelegate>
@end

@implementation WebDelegate
// A redirect could send the sign-in token to another server, so it counts as the answer.
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
             completionHandler:(void (^)(NSURLRequest *))completionHandler {
    (void)session; (void)task; (void)response; (void)request;
    completionHandler(nil);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveResponse:(NSURLResponse *)response
    completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler {
    (void)session;
    WebAnswer *answer = answerTo((uint32_t)task.taskIdentifier);
    [answer.changed lock];
    answer.status = ((NSHTTPURLResponse *)response).statusCode;
    [answer.changed broadcast];
    [answer.changed unlock];
    completionHandler(answer ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
    (void)session;
    WebAnswer *answer = answerTo((uint32_t)task.taskIdentifier);
    [answer.changed lock];
    [answer.body appendData:data];
    [answer.changed broadcast];
    [answer.changed unlock];
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    (void)session;
    if (error && error.code != NSURLErrorCancelled) NSLog(@"No answer from the server: %@ (%ld)", error.domain, (long)error.code);
    WebAnswer *answer = answerTo((uint32_t)task.taskIdentifier);
    [answer.changed lock];
    answer.isDone = YES;
    [answer.changed broadcast];
    [answer.changed unlock];
}
@end

static NSURLSession *session(void) {
    static NSURLSession *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        // Ephemeral: answers hold private data, so none of them are written to the disk.
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.HTTPShouldSetCookies = NO;
        config.URLCache = nil;
        config.timeoutIntervalForRequest = silence + 10; // the functions below give up before that
        shared = [NSURLSession sessionWithConfiguration:config delegate:[WebDelegate new] delegateQueue:nil];
    });
    return shared;
}

void youngblood_web_close(uint32_t id);

static NSString *string(const uint8_t *bytes, size_t length) {
    return [[NSString alloc] initWithBytes:bytes ?: (const uint8_t *)"" length:length encoding:NSUTF8StringEncoding] ?: @"";
}

uint64_t youngblood_web_open(const uint8_t *method, size_t methodLength, const uint8_t *url, size_t urlLength,
                            const uint8_t *headers, size_t headersLength, const uint8_t *body, size_t bodyLength,
                            uint64_t timeoutMs) {
    @autoreleasepool {
        NSURL *address = [NSURL URLWithString:string(url, urlLength)];
        if (!address) return 0;
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:address];
        request.HTTPMethod = string(method, methodLength);
        if (bodyLength) request.HTTPBody = [NSData dataWithBytes:body length:bodyLength];
        for (NSString *line in [string(headers, headersLength) componentsSeparatedByString:@"\n"]) {
            NSRange colon = [line rangeOfString:@": "];
            if (colon.location == NSNotFound) continue;
            [request setValue:[line substringFromIndex:NSMaxRange(colon)] forHTTPHeaderField:[line substringToIndex:colon.location]];
        }

        WebAnswer *answer = [WebAnswer new];
        NSURLSessionDataTask *task = answer.task = [session() dataTaskWithRequest:request];
        uint32_t id = (uint32_t)task.taskIdentifier;
        @synchronized(answers()) { answers()[@(id)] = answer; }
        [task resume];
        [WebLine.current follow:task];
        [answer.changed lock];
        [answer waitForStatus:YES atMost:timeoutMs / 1000.0];
        NSInteger status = answer.status;
        [answer.changed unlock];
        if (status < 100 || status > 999) {
            youngblood_web_close(id);
            return 0;
        }
        return ((uint64_t)id << 16) | (uint64_t)status;
    }
}

// Returns what has arrived, and waits only if that is nothing. An answer that breaks off ends early, which its reader
// notices because the JSON isn't complete.
uint64_t youngblood_web_read(uint32_t id, uint8_t *out, size_t length) {
    @autoreleasepool {
        WebAnswer *answer = answerTo(id);
        [answer.changed lock];
        [answer waitForStatus:NO atMost:silence];
        NSUInteger count = MIN(length, answer.body.length);
        if (count) {
            [answer.body getBytes:out range:NSMakeRange(0, count)];
            [answer.body replaceBytesInRange:NSMakeRange(0, count) withBytes:NULL length:0];
        }
        [answer.changed unlock];
        return count;
    }
}

void youngblood_web_close(uint32_t id) {
    @autoreleasepool {
        WebAnswer *answer = answerTo(id);
        @synchronized(answers()) { [answers() removeObjectForKey:@(id)]; }
        [answer.task cancel];
    }
}
