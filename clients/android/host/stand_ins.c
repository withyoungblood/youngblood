// Stands in for Java in the package's tests, which don't run on Android. shell_tests.blood uses it.
#ifndef __ANDROID__
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

static uint64_t last_job, picks, follows, last_news;

uint64_t youngblood_test_last_job(void) { return last_job; }
uint64_t youngblood_test_picks(void) { return picks; }
uint64_t youngblood_test_follows(void) { return follows; }
uint64_t youngblood_test_last_news(void) { return last_news; }

void youngblood_send(uint64_t app, uint64_t job) { (void)app; last_job = job; }
void youngblood_live_follow(uint64_t app, const uint8_t *token, size_t length) { (void)app; (void)token; (void)length; follows++; }
bool youngblood_live_deliver(uint64_t news) { last_news = news; return true; }
uint64_t youngblood_server(uint8_t *out, size_t length) {
    static const char address[] = "http://localhost:12080";
    if (length < sizeof address - 1) return 0;
    memcpy(out, address, sizeof address - 1);
    return sizeof address - 1;
}
uint64_t youngblood_time_zone(uint8_t *out, size_t length) { (void)out; (void)length; return 0; }
void youngblood_time_pick(uint64_t app, int64_t seconds, bool is_empty, bool can_clear) {
    (void)app; (void)seconds; (void)is_empty; (void)can_clear;
    picks++;
}

int64_t youngblood_vault_get(const uint8_t *name, size_t name_length, uint8_t *out, size_t length) {
    static const char saved[] = "{\"token\":\"abc\",\"user\":{\"id\":1,\"name\":\"Ada\",\"email\":\"ada@example.com\"}}";
    (void)name; (void)name_length;
    if (length < sizeof saved - 1) return -1;
    memcpy(out, saved, sizeof saved - 1);
    return sizeof saved - 1;
}
bool youngblood_vault_set(const uint8_t *name, size_t name_length, const uint8_t *secret, size_t length) {
    (void)name; (void)name_length; (void)secret; (void)length;
    return true;
}
bool youngblood_vault_delete(const uint8_t *name, size_t name_length) { (void)name; (void)name_length; return true; }

// A server that tells about one changed resource and then hangs up.
static const char news[] = "event: changed\ndata: {\"resource\":\"loans\"}\n\n";
static size_t told;
uint64_t youngblood_web_open(const uint8_t *method, size_t method_length, const uint8_t *url, size_t url_length,
                            const uint8_t *headers, size_t headers_length, const uint8_t *body, size_t body_length,
                            uint64_t timeout_ms) {
    (void)method; (void)method_length; (void)url; (void)url_length; (void)headers; (void)headers_length;
    (void)body; (void)body_length; (void)timeout_ms;
    told = 0;
    return (1 << 16) | 200;
}
uint64_t youngblood_web_read(uint32_t id, uint8_t *out, size_t length) {
    (void)id;
    size_t left = sizeof news - 1 - told;
    if (length > left) length = left;
    memcpy(out, news + told, length);
    told += length;
    return length;
}
void youngblood_web_close(uint32_t id) { (void)id; }
#endif
