#include "synth.hpp"

#include <atomic>
#include <cstring>

#include "RHVoice.h"

namespace readaloud {
namespace {

constexpr char kVoice[] = "Suze";

// What the engine hands back while a message is spoken.
struct Sink {
  Audio* audio;
  const std::atomic<bool>* cancelled;
};

int SetSampleRate(int sample_rate, void* user_data) {
  static_cast<Sink*>(user_data)->audio->sample_rate = sample_rate;
  return 1;
}

int PlaySpeech(const short* samples, unsigned int count, void* user_data) {
  auto* sink = static_cast<Sink*>(user_data);
  if (sink->cancelled->load()) return 0;  // stops the synthesis
  sink->audio->samples.insert(sink->audio->samples.end(), samples,
                              samples + count);
  return 1;
}

}  // namespace

Synth::~Synth() {
  if (engine_) RHVoice_delete_tts_engine(static_cast<RHVoice_tts_engine>(engine_));
}

bool Synth::Init(const std::string& data_dir, std::string* error) {
  if (engine_) return true;
  RHVoice_init_params params;
  std::memset(&params, 0, sizeof(params));
  params.data_path = data_dir.c_str();
  params.config_path = data_dir.c_str();
  params.callbacks.set_sample_rate = SetSampleRate;
  params.callbacks.play_speech = PlaySpeech;
  RHVoice_tts_engine engine = RHVoice_new_tts_engine(&params);
  if (!engine) {
    if (error) *error = "The RHVoice engine did not start; is " + data_dir +
                        " a folder with languages and voices?";
    return false;
  }
  engine_ = engine;
  bool found = false;
  const RHVoice_voice_info* voices = RHVoice_get_voices(engine);
  for (unsigned i = 0; i < RHVoice_get_number_of_voices(engine); ++i) {
    if (std::strcmp(voices[i].name, kVoice) == 0) found = true;
  }
  if (!found) {
    if (error) *error = "The voice Suze is not in " + data_dir;
    RHVoice_delete_tts_engine(engine);
    engine_ = nullptr;
    return false;
  }
  return true;
}

bool Synth::Synthesize(const std::string& text, double rate, Audio* out,
                       std::string* error) {
  if (!engine_) {
    if (error) *error = "The engine was not started.";
    return false;
  }
  out->samples.clear();
  out->sample_rate = 0;
  cancelled_.store(false);
  if (text.empty()) return true;

  RHVoice_synth_params params;
  std::memset(&params, 0, sizeof(params));
  params.voice_profile = kVoice;
  // As on iOS (RHSpeechUtterance.rate): the speed is the engine's relative
  // rate, a multiple of the voice's own.
  params.relative_rate = rate;
  params.relative_pitch = 1.0;
  params.relative_volume = 1.0;
  params.punctuation_mode = RHVoice_punctuation_some;
  params.capitals_mode = RHVoice_capitals_default;

  // As on iOS: SSML, with the characters it gives a meaning to escaped.
  std::string ssml = "<speak>";
  for (char c : text) {
    switch (c) {
      case '&': ssml += "&amp;"; break;
      case '<': ssml += "&lt;"; break;
      case '>': ssml += "&gt;"; break;
      default: ssml += c;
    }
  }
  ssml += "</speak>";

  Sink sink{out, &cancelled_};
  RHVoice_message message = RHVoice_new_message(
      static_cast<RHVoice_tts_engine>(engine_), ssml.c_str(),
      static_cast<unsigned int>(ssml.size()), RHVoice_message_ssml, &params,
      &sink);
  if (!message) {
    if (error) *error = "The engine refused the text.";
    return false;
  }
  const int ok = RHVoice_speak(message);
  RHVoice_delete_message(message);
  if (cancelled_.load()) {
    if (error) *error = "Cancelled.";
    return false;
  }
  if (!ok) {
    if (error) *error = "Synthesis failed.";
    return false;
  }
  return true;
}

}  // namespace readaloud
