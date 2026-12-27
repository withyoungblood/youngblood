// Carries calls from Kotlin's `Blood`, in MainActivity.kt, to the functions in exports.blood.
#include <stdint.h>
#ifdef __ANDROID__
#include <jni.h>
#include <stdbool.h>
#include <stddef.h>

extern uint64_t checklist_open(void);
extern bool checklist_close(uint64_t app);
extern void checklist_use(uint64_t app, const uint8_t *key, size_t key_length, const uint8_t *value, size_t value_length);
extern uint64_t checklist_read(uint64_t app, uint8_t *out, size_t length);
extern int32_t blood_last_trap_code(void);
extern const char *blood_last_trap_msg(void);

// After an error in the Blood code, the app's state is lost.
static void check(JNIEnv *env) { if (blood_last_trap_code()) (*env)->FatalError(env, blood_last_trap_msg()); }

static jlong app_open(JNIEnv *env, jclass cls) {
    (void)cls;
    uint64_t app = checklist_open();
    check(env);
    return (jlong)app;
}

static void app_close(JNIEnv *env, jclass cls, jlong app) {
    (void)cls;
    checklist_close((uint64_t)app);
    check(env);
}

static jbyte *bytes(JNIEnv *env, jbyteArray array) {
    jbyte *made = (*env)->GetByteArrayElements(env, array, NULL);
    if (!made) (*env)->FatalError(env, "no memory left");
    return made;
}

static void app_use(JNIEnv *env, jclass cls, jlong app, jbyteArray key, jbyteArray value) {
    (void)cls;
    jbyte *k = bytes(env, key), *v = bytes(env, value);
    checklist_use((uint64_t)app, (const uint8_t *)k, (size_t)(*env)->GetArrayLength(env, key), (const uint8_t *)v, (size_t)(*env)->GetArrayLength(env, value));
    check(env);
    (*env)->ReleaseByteArrayElements(env, key, k, JNI_ABORT);
    (*env)->ReleaseByteArrayElements(env, value, v, JNI_ABORT);
}

static jbyteArray app_read(JNIEnv *env, jclass cls, jlong app) {
    (void)cls;
    uint64_t length = checklist_read((uint64_t)app, NULL, 0);
    check(env);
    jbyteArray json = (*env)->NewByteArray(env, (jsize)length);
    if (!json) return NULL; // Kotlin gets the exception
    jbyte *out = bytes(env, json);
    checklist_read((uint64_t)app, (uint8_t *)out, length);
    check(env);
    (*env)->ReleaseByteArrayElements(env, json, out, 0);
    return json;
}

int32_t checklist_load(uint64_t vm) {
    JNIEnv *env = NULL;
    if ((*(JavaVM *)vm)->GetEnv((JavaVM *)vm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) return JNI_ERR;
    jclass blood = (*env)->FindClass(env, "checklist/Blood");
    if (!blood) return JNI_ERR;
    const JNINativeMethod methods[] = {
        {"open", "()J", app_open}, {"close", "(J)V", app_close}, {"use", "(J[B[B)V", app_use}, {"read", "(J)[B", app_read},
    };
    return (*env)->RegisterNatives(env, blood, methods, 4) == JNI_OK ? JNI_VERSION_1_6 : JNI_ERR;
}
#else
int32_t checklist_load(uint64_t vm) { (void)vm; return -1; }
#endif
