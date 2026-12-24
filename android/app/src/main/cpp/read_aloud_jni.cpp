// The bridge between ReadAloudNative.kt and synth.cpp.
#include <jni.h>

#include <memory>
#include <mutex>
#include <string>

#include "synth.hpp"

namespace {

std::mutex g_lock;  // guards g_synth and g_error; held while speaking
std::unique_ptr<readaloud::Synth> g_synth;
std::string g_error;

// Cancel must not wait for the lock a synthesis in progress holds, so it
// reaches the engine through this pointer, set once at init.
std::atomic<readaloud::Synth*> g_cancel_target{nullptr};

std::string ToString(JNIEnv* env, jstring s) {
  const char* chars = env->GetStringUTFChars(s, nullptr);
  std::string result(chars ? chars : "");
  if (chars) env->ReleaseStringUTFChars(s, chars);
  return result;
}

// The text arrives as real UTF-8 bytes: Java's own string encoding is not
// UTF-8 for characters outside the basic plane.
std::string ToString(JNIEnv* env, jbyteArray bytes) {
  const jsize length = env->GetArrayLength(bytes);
  std::string result(static_cast<size_t>(length), '\0');
  env->GetByteArrayRegion(bytes, 0, length,
                          reinterpret_cast<jbyte*>(&result[0]));
  return result;
}

}  // namespace

extern "C" {

// Starts the engine on a folder with `languages` and `voices`.
JNIEXPORT jboolean JNICALL
Java_com_pravoslaven_pravoslaven_ReadAloudNative_init(JNIEnv* env, jobject,
                                                      jstring data_dir) {
  std::lock_guard<std::mutex> hold(g_lock);
  try {
    if (!g_synth) g_synth = std::make_unique<readaloud::Synth>();
    const bool ok = g_synth->Init(ToString(env, data_dir), &g_error);
    if (ok) g_cancel_target.store(g_synth.get());
    return ok ? JNI_TRUE : JNI_FALSE;
  } catch (...) {
    g_error = "The engine threw while starting.";
    return JNI_FALSE;
  }
}

// The text as 16-bit samples, or null (see lastError). rate_out[0] is set to
// the sample rate. A cancelled synthesis answers null.
JNIEXPORT jshortArray JNICALL
Java_com_pravoslaven_pravoslaven_ReadAloudNative_synthesize(
    JNIEnv* env, jobject, jbyteArray text, jdouble rate, jintArray rate_out) {
  std::lock_guard<std::mutex> hold(g_lock);
  if (!g_synth) {
    g_error = "init was not called";
    return nullptr;
  }
  try {
    readaloud::Audio audio;
    if (!g_synth->Synthesize(ToString(env, text), rate, &audio, &g_error)) {
      return nullptr;
    }
    jint sample_rate = audio.sample_rate;
    env->SetIntArrayRegion(rate_out, 0, 1, &sample_rate);
    const jsize count = static_cast<jsize>(audio.samples.size());
    jshortArray result = env->NewShortArray(count);
    if (!result) return nullptr;
    env->SetShortArrayRegion(result, 0, count, audio.samples.data());
    return result;
  } catch (...) {
    g_error = "The engine threw while speaking.";
    return nullptr;
  }
}

// Cuts the synthesis in progress short. Safe to call from any thread.
JNIEXPORT void JNICALL
Java_com_pravoslaven_pravoslaven_ReadAloudNative_cancel(JNIEnv*, jobject) {
  if (auto* synth = g_cancel_target.load()) synth->Cancel();
}

JNIEXPORT jstring JNICALL
Java_com_pravoslaven_pravoslaven_ReadAloudNative_lastError(JNIEnv* env, jobject) {
  std::lock_guard<std::mutex> hold(g_lock);
  return env->NewStringUTF(g_error.c_str());
}

}  // extern "C"
