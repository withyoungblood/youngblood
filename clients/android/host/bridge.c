// Carries calls between the Blood code and the Java classes Requests, Live, Web, Vault and Times.
//
// Blood calls these functions on Java's own threads only: the view's or the main one, and the ones in Requests and Live.
//
// An app is of one of two kinds. Either Blood draws it in a BloodView, or ScreensActivity shows it with Jetpack Compose. Each
// kind has only its own Java classes and exports, so the names of both are weak here.
#ifdef __ANDROID__ // the package's tests run on other systems, which have none of this
#include <android/log.h>
#include <jni.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// Where Blood draws.
extern int32_t blood_android_register_view(uint64_t vm) __attribute__((weak));
// With Compose.
extern uint64_t youngblood_open(void) __attribute__((weak));
extern bool youngblood_close(uint64_t app) __attribute__((weak));
extern void youngblood_event(uint64_t app, uint32_t kind, const uint8_t *data, size_t length) __attribute__((weak));
extern uint64_t youngblood_screens(uint64_t app, uint8_t *out, size_t length) __attribute__((weak));

extern int32_t blood_thread_enter(void);
extern void blood_thread_leave(void);
extern int32_t blood_last_trap_code(void);
extern const char *blood_last_trap_msg(void);
extern uint64_t youngblood_carry_out(uint64_t job);
extern uint64_t youngblood_listen(const uint8_t *token, size_t length);
extern void youngblood_forget(uint64_t answer);

static JavaVM *g_vm;
static jclass g_requests, g_live, g_web, g_vault, g_times;
static jmethodID g_send, g_live_follow, g_live_deliver, g_web_server, g_web_open, g_web_read, g_web_close, g_vault_get, g_vault_set, g_vault_delete, g_times_zone, g_times_pick;

_Noreturn static void stop(const char *why) {
    __android_log_assert(NULL, "Youngblood", "%s", why && *why ? why : "Blood stopped");
}

static JNIEnv *java(void) {
    JNIEnv *env = NULL;
    if ((*g_vm)->GetEnv(g_vm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) stop("Blood called Java on a thread of its own");
    return env;
}

// The Java methods catch what they expect. Anything else, such as no memory left, ends the app with a report.
static void check(JNIEnv *env) {
    if (!(*env)->ExceptionCheck(env)) return;
    (*env)->ExceptionDescribe(env);
    stop("a Java exception reached Blood");
}

static jbyteArray array(JNIEnv *env, const uint8_t *bytes, size_t length) {
    jbyteArray made = (*env)->NewByteArray(env, (jsize)length);
    check(env);
    if (length) (*env)->SetByteArrayRegion(env, made, 0, (jsize)length, (const jbyte *)bytes);
    return made;
}

void youngblood_send(uint64_t app, uint64_t job) {
    JNIEnv *env = java();
    (*env)->CallStaticVoidMethod(env, g_requests, g_send, (jlong)app, (jlong)job);
    check(env);
}

void youngblood_live_follow(uint64_t app, const uint8_t *token, size_t length) {
    JNIEnv *env = java();
    jbyteArray session = array(env, token, length);
    (*env)->CallStaticVoidMethod(env, g_live, g_live_follow, (jlong)app, session);
    check(env);
    (*env)->DeleteLocalRef(env, session);
}

bool youngblood_live_deliver(uint64_t news) {
    JNIEnv *env = java();
    jboolean done = (*env)->CallStaticBooleanMethod(env, g_live, g_live_deliver, (jlong)news);
    check(env);
    return done;
}

uint64_t youngblood_web_open(const uint8_t *method, size_t method_length, const uint8_t *url, size_t url_length,
                            const uint8_t *headers, size_t headers_length, const uint8_t *body, size_t body_length,
                            uint64_t timeout_ms) {
    JNIEnv *env = java();
    if ((*env)->PushLocalFrame(env, 8)) check(env);
    jlong answer = (*env)->CallStaticLongMethod(env, g_web, g_web_open, array(env, method, method_length),
        array(env, url, url_length), array(env, headers, headers_length), array(env, body, body_length), (jlong)timeout_ms);
    check(env);
    (*env)->PopLocalFrame(env, NULL);
    return (uint64_t)answer;
}

uint64_t youngblood_web_read(uint32_t id, uint8_t *out, size_t length) {
    JNIEnv *env = java();
    jbyteArray part = (*env)->CallStaticObjectMethod(env, g_web, g_web_read, (jint)id, (jint)(length < INT32_MAX ? length : INT32_MAX));
    check(env);
    jsize count = (*env)->GetArrayLength(env, part);
    (*env)->GetByteArrayRegion(env, part, 0, count, (jbyte *)out);
    (*env)->DeleteLocalRef(env, part);
    return (uint64_t)count;
}

void youngblood_web_close(uint32_t id) {
    JNIEnv *env = java();
    (*env)->CallStaticVoidMethod(env, g_web, g_web_close, (jint)id);
    check(env);
}

int64_t youngblood_vault_get(const uint8_t *name, size_t name_length, uint8_t *out, size_t length) {
    JNIEnv *env = java();
    if ((*env)->PushLocalFrame(env, 4)) check(env);
    jbyteArray secret = (*env)->CallStaticObjectMethod(env, g_vault, g_vault_get, array(env, name, name_length));
    check(env);
    int64_t count = secret ? (*env)->GetArrayLength(env, secret) : -1;
    if (count > (int64_t)length) count = -1;
    if (count > 0) (*env)->GetByteArrayRegion(env, secret, 0, (jsize)count, (jbyte *)out);
    (*env)->PopLocalFrame(env, NULL);
    return count;
}

bool youngblood_vault_set(const uint8_t *name, size_t name_length, const uint8_t *secret, size_t length) {
    JNIEnv *env = java();
    if ((*env)->PushLocalFrame(env, 4)) check(env);
    jboolean done = (*env)->CallStaticBooleanMethod(env, g_vault, g_vault_set, array(env, name, name_length), array(env, secret, length));
    check(env);
    (*env)->PopLocalFrame(env, NULL);
    return done;
}

bool youngblood_vault_delete(const uint8_t *name, size_t name_length) {
    JNIEnv *env = java();
    if ((*env)->PushLocalFrame(env, 4)) check(env);
    jboolean done = (*env)->CallStaticBooleanMethod(env, g_vault, g_vault_delete, array(env, name, name_length));
    check(env);
    (*env)->PopLocalFrame(env, NULL);
    return done;
}

// Returns the length of the list, or 0 if it doesn't fit.
uint64_t youngblood_time_zone(uint8_t *out, size_t length) {
    JNIEnv *env = java();
    jbyteArray changes = (*env)->CallStaticObjectMethod(env, g_times, g_times_zone);
    check(env);
    jsize count = (*env)->GetArrayLength(env, changes);
    if ((size_t)count > length) count = 0;
    (*env)->GetByteArrayRegion(env, changes, 0, count, (jbyte *)out);
    (*env)->DeleteLocalRef(env, changes);
    return (uint64_t)count;
}

void youngblood_time_pick(uint64_t app, int64_t seconds, bool is_empty, bool can_clear) {
    JNIEnv *env = java();
    (*env)->CallStaticVoidMethod(env, g_times, g_times_pick, (jlong)app, (jlong)seconds, (jboolean)is_empty, (jboolean)can_clear);
    check(env);
}

static jlong carry_out(JNIEnv *env, jclass cls, jlong job) {
    (void)env; (void)cls;
    if (blood_thread_enter() != 0) stop("Blood can't run on this thread");
    uint64_t answer = youngblood_carry_out((uint64_t)job);
    if (!answer) stop(blood_last_trap_msg());
    blood_thread_leave();
    return (jlong)answer;
}

static jlong listen(JNIEnv *env, jclass cls, jbyteArray token) {
    (void)cls;
    if (blood_thread_enter() != 0) stop("Blood can't run on this thread");
    jsize length = (*env)->GetArrayLength(env, token);
    jbyte *bytes = (*env)->GetByteArrayElements(env, token, NULL);
    if (!bytes) check(env);
    uint64_t next = youngblood_listen((const uint8_t *)bytes, (size_t)length);
    (*env)->ReleaseByteArrayElements(env, token, bytes, JNI_ABORT);
    if (!next) stop(blood_last_trap_msg());
    blood_thread_leave();
    return (jlong)next;
}

static void forget(JNIEnv *env, jclass cls, jlong answer) {
    (void)env; (void)cls;
    if (blood_thread_enter() != 0) stop("Blood can't run on this thread");
    youngblood_forget((uint64_t)answer);
    blood_thread_leave();
}

// The functions of Blood.java, which run on the main thread. Like the thread of Blood's own view, it stays for as long as the
// app does, so it needs no blood_thread_enter.
static void check_trap(void) { if (blood_last_trap_code()) stop(blood_last_trap_msg()); }

static jlong app_open(JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
    uint64_t app = youngblood_open();
    check_trap();
    return (jlong)app;
}

static void app_close(JNIEnv *env, jclass cls, jlong app) {
    (void)env; (void)cls;
    youngblood_close((uint64_t)app);
    check_trap();
}

static void app_event(JNIEnv *env, jclass cls, jlong app, jint kind, jbyteArray data) {
    (void)cls;
    jsize length = (*env)->GetArrayLength(env, data);
    jbyte *bytes = (*env)->GetByteArrayElements(env, data, NULL);
    if (!bytes) check(env);
    youngblood_event((uint64_t)app, (uint32_t)kind, (const uint8_t *)bytes, (size_t)length);
    check_trap();
    (*env)->ReleaseByteArrayElements(env, data, bytes, JNI_ABORT);
}

static jbyteArray app_screens(JNIEnv *env, jclass cls, jlong app) {
    (void)cls;
    // Stays for the next time, because this runs after each key that is typed.
    static uint8_t *room;
    static size_t size;
    for (;;) {
        uint64_t length = youngblood_screens((uint64_t)app, room, size);
        check_trap();
        if (length <= size) return array(env, room, (size_t)length);
        free(room);
        size = (size_t)length * 2;
        if (size > INT32_MAX || !(room = malloc(size))) stop("no memory for the screens");
    }
}

// Returns the length of the address, or 0 if it doesn't fit.
uint64_t youngblood_server(uint8_t *out, size_t length) {
    JNIEnv *env = java();
    jbyteArray address = (*env)->CallStaticObjectMethod(env, g_web, g_web_server);
    check(env);
    jsize count = (*env)->GetArrayLength(env, address);
    if ((size_t)count > length) count = 0;
    (*env)->GetByteArrayRegion(env, address, 0, count, (jbyte *)out);
    (*env)->DeleteLocalRef(env, address);
    return (uint64_t)count;
}

static bool find(JNIEnv *env, const char *name, jclass *out) {
    jclass found = (*env)->FindClass(env, name);
    if (found) *out = (*env)->NewGlobalRef(env, found);
    return found && *out;
}

// Not JNI_OnLoad itself, because Blood exports only its own functions from the library.
int32_t youngblood_load(uint64_t vm) {
    g_vm = (JavaVM *)(uintptr_t)vm;
    JNIEnv *env = java();
    if (!find(env, "youngblood/android/Requests", &g_requests) || !find(env, "youngblood/android/Live", &g_live)
        || !find(env, "youngblood/android/Web", &g_web) || !find(env, "youngblood/android/Vault", &g_vault) || !find(env, "youngblood/android/Times", &g_times)) return JNI_ERR;
    // A missing method leaves an exception for System.loadLibrary.
    if (!(g_send = (*env)->GetStaticMethodID(env, g_requests, "send", "(JJ)V"))
        || !(g_live_follow = (*env)->GetStaticMethodID(env, g_live, "follow", "(J[B)V"))
        || !(g_live_deliver = (*env)->GetStaticMethodID(env, g_live, "deliver", "(J)Z"))
        || !(g_web_server = (*env)->GetStaticMethodID(env, g_web, "server", "()[B"))
        || !(g_web_open = (*env)->GetStaticMethodID(env, g_web, "open", "([B[B[B[BJ)J"))
        || !(g_web_read = (*env)->GetStaticMethodID(env, g_web, "read", "(II)[B"))
        || !(g_web_close = (*env)->GetStaticMethodID(env, g_web, "close", "(I)V"))
        || !(g_vault_get = (*env)->GetStaticMethodID(env, g_vault, "get", "([B)[B"))
        || !(g_vault_set = (*env)->GetStaticMethodID(env, g_vault, "set", "([B[B)Z"))
        || !(g_vault_delete = (*env)->GetStaticMethodID(env, g_vault, "delete", "([B)Z"))
        || !(g_times_zone = (*env)->GetStaticMethodID(env, g_times, "zone", "()[B"))) return JNI_ERR;
    const JNINativeMethod methods[] = {{"carryOut", "(J)J", carry_out}, {"forget", "(J)V", forget}};
    if ((*env)->RegisterNatives(env, g_requests, methods, 2) != JNI_OK) return JNI_ERR;
    const JNINativeMethod live = {"listen", "([B)J", listen};
    if ((*env)->RegisterNatives(env, g_live, &live, 1) != JNI_OK) return JNI_ERR;
    if (blood_android_register_view) {
        if (!(g_times_pick = (*env)->GetStaticMethodID(env, g_times, "pick", "(JJZZ)V"))) return JNI_ERR;
        return blood_android_register_view(vm);
    }
    jclass blood = (*env)->FindClass(env, "youngblood/android/Blood");
    if (!blood) return JNI_ERR;
    const JNINativeMethod app[] = {
        {"open", "()J", app_open}, {"close", "(J)V", app_close}, {"event", "(JI[B)V", app_event}, {"screens", "(J)[B", app_screens},
    };
    return (*env)->RegisterNatives(env, blood, app, 4) == JNI_OK ? JNI_VERSION_1_6 : JNI_ERR;
}
#endif
