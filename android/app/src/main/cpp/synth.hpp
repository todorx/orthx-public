// Speaks Macedonian with the RHVoice engine and the Suze voice, through the
// engine's C API (RHVoice.h). No Android in here, so the same code is checked
// on a computer and runs in the app.
#pragma once

#include <atomic>
#include <string>
#include <vector>

namespace readaloud {

struct Audio {
  int sample_rate = 0;
  std::vector<short> samples;  // 16-bit mono
};

class Synth {
 public:
  Synth() = default;
  ~Synth();
  Synth(const Synth&) = delete;
  Synth& operator=(const Synth&) = delete;

  // Starts the engine on a folder that holds `languages` and `voices`.
  // Returns false, with `error` set, when the engine or the voice is missing.
  bool Init(const std::string& data_dir, std::string* error);

  // Speaks `text` (UTF-8) at `rate` (the app's speeds, 0.75 to 1.5; 1 is
  // normal) and collects the whole of it in `out`. Returns false when the
  // synthesis was cancelled, with whatever was made so far in `out`.
  bool Synthesize(const std::string& text, double rate, Audio* out,
                  std::string* error);

  // Cuts the synthesis in progress short; callable from any thread. The next
  // Synthesize starts afresh.
  void Cancel() { cancelled_.store(true); }

 private:
  void* engine_ = nullptr;  // RHVoice_tts_engine
  std::atomic<bool> cancelled_{false};
};

}  // namespace readaloud
