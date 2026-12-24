import AVFoundation
import Flutter
import RHVoiceObjC
import UIKit

/// Reads Macedonian aloud for lib/services/read_aloud.dart, with the RHVoice
/// engine and the Suze voice built into the app (ios/ThirdParty/RHVoice-spm
/// and the RHVoiceData folder in the bundle). Nothing is downloaded.
///
/// Dart sends a list of utterances (verses, sentences of a prayer) and the
/// one to start at. Each is synthesized to a buffer on a background queue
/// while the one before it plays, so the reading runs on without gaps, and
/// played with AVAudioEngine. Progress goes back as `event` calls carrying
/// the session number Dart gave, so news of a reading Dart has already left
/// behind is recognised and ignored.
///
/// Reading pauses when another app or a call takes the audio, when the
/// headphones are unplugged and when the app goes to the background; Dart is
/// told, and the reader resumes it. The screen is kept awake while reading,
/// so a long житие is not cut off by the auto-lock.
final class ReadAloudChannel: NSObject {
  private let channel: FlutterMethodChannel

  /// The only queue that touches RHVoice.
  private let synthQueue = DispatchQueue(label: "pravoslaven.read_aloud.synth", qos: .userInitiated)
  private var synthesizer: RHSpeechSynthesizer?
  private var voice: RHSpeechSynthesisVoice?
  private var voiceLoaded = false

  private var engine = AVAudioEngine()
  private var player = AVAudioPlayerNode()
  private var connectedFormat: AVAudioFormat?

  // Reading state; main thread only.
  private var items: [String] = []
  private var session = 0
  private var rate = 1.0
  private var current = 0
  private var active = false
  private var paused = false
  private var resumeAfterInterruption = false
  /// Bumped whenever what is synthesized or scheduled stops being wanted.
  private var generation = 0
  private var buffers: [Int: AVAudioPCMBuffer] = [:]
  /// Items being synthesized, by the request that will deliver them.
  private var pending: [Int: Int] = [:]
  private var nextRequest = 0
  private var scheduled: Int?
  /// How many items past the playing one are synthesized ahead.
  private let lookAhead = 2

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "pravoslaven/read_aloud", binaryMessenger: messenger)
    super.init()
    engine.attach(player)
    observe(engine)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result) ?? result(nil)
    }
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(audioInterrupted(_:)),
      name: AVAudioSession.interruptionNotification, object: nil)
    center.addObserver(
      self, selector: #selector(routeChanged(_:)),
      name: AVAudioSession.routeChangeNotification, object: nil)
    center.addObserver(
      self, selector: #selector(mediaServicesReset(_:)),
      name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    center.addObserver(
      self, selector: #selector(enteredBackground(_:)),
      name: UIApplication.didEnterBackgroundNotification, object: nil)
  }

  // MARK: - Calls from Dart

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "isAvailable":
      loadVoice { result($0 != nil) }
    case "speak":
      guard let texts = args["items"] as? [String], !texts.isEmpty else {
        result(FlutterError(code: "bad_args", message: "speak needs items", details: nil))
        return
      }
      let start = args["startIndex"] as? Int ?? 0
      let rate = args["rate"] as? Double ?? 1.0
      let session = args["session"] as? Int ?? 0
      speak(texts, from: start, rate: rate, session: session, result: result)
    case "pause":
      pause(notify: false)
      result(nil)
    case "resume":
      resume(notify: false)
      result(nil)
    case "stop":
      stop()
      result(nil)
    case "setRate":
      setRate(args["rate"] as? Double ?? 1.0)
      result(nil)
    #if DEBUG
      case "synthesizeToFile":
        synthesizeToFile(
          args["text"] as? String ?? "", path: args["path"] as? String ?? "", result: result)
    #endif
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func speak(
    _ texts: [String], from start: Int, rate: Double, session: Int,
    result: @escaping FlutterResult
  ) {
    loadVoice { [weak self] voice in
      guard let self else { return result(nil) }
      guard voice != nil else {
        result(FlutterError(code: "unavailable", message: "The Macedonian voice did not load.", details: nil))
        return
      }
      self.halt()
      do {
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.playback, mode: .spokenAudio)
        try audio.setActive(true)
      } catch {
        result(FlutterError(code: "audio_session", message: error.localizedDescription, details: nil))
        return
      }
      self.items = texts
      self.session = session
      self.rate = rate
      self.current = min(max(start, 0), texts.count - 1)
      self.active = true
      self.paused = false
      UIApplication.shared.isIdleTimerDisabled = true
      self.prepare(self.current)
      result(nil)
    }
  }

  private func pause(notify: Bool) {
    guard active, !paused else { return }
    paused = true
    player.pause()
    engine.pause()
    UIApplication.shared.isIdleTimerDisabled = false
    if notify { send("paused") }
  }

  private func resume(notify: Bool) {
    guard active, paused else { return }
    do {
      try AVAudioSession.sharedInstance().setActive(true)
      if !engine.isRunning { try engine.start() }
    } catch {
      send("error", message: error.localizedDescription)
      return
    }
    paused = false
    UIApplication.shared.isIdleTimerDisabled = true
    if scheduled != nil {
      player.play()
    } else {
      prepare(current)
    }
    if notify { send("resumed") }
  }

  private func stop() {
    guard active else { return }
    halt()
    deactivate()
  }

  /// A new speed applies from the next item: the one playing carries on,
  /// and whatever was synthesized ahead at the old speed is thrown away.
  private func setRate(_ value: Double) {
    rate = value
    guard active else { return }
    pending.removeAll()
    for index in buffers.keys where index != scheduled {
      buffers.removeValue(forKey: index)
    }
    prefetch(after: scheduled ?? current - 1)
    if scheduled == nil { prepare(current) }
  }

  // MARK: - Synthesis

  /// Loads RHVoice and finds Suze on the synth queue, once; [done] runs on
  /// the main thread with the voice, or nil when it did not load.
  private func loadVoice(_ done: @escaping (RHSpeechSynthesisVoice?) -> Void) {
    synthQueue.async { [weak self] in
      guard let self else { return }
      if !self.voiceLoaded {
        self.voiceLoaded = true
        let synthesizer = RHSpeechSynthesizer()
        // RHSpeechSynthesizer's synchronous path is not in its public header
        // (RHVoice-spm 1.18.3). The public ones either give no completion or
        // deactivate the app's audio session after every utterance, which
        // would cut off the item playing while the next one is made.
        if synthesizer.responds(to: #selector(RHSpeechSynthesizer.synthesizeInternal(utterance:toFileAtPath:))) {
          let voices = RHSpeechSynthesisVoice.speechVoices()
          self.voice =
            voices.first { $0.name.lowercased() == "suze" }
            ?? voices.first { $0.language.code.lowercased().hasPrefix("mk") }
          self.synthesizer = synthesizer
        }
        if self.voice == nil { NSLog("ReadAloud: the Suze voice did not load") }
      }
      let voice = self.voice
      DispatchQueue.main.async { done(voice) }
    }
  }

  /// Makes sure item [index] is synthesized or on its way, and plays it as
  /// soon as it is ready if it is the current one.
  private func prepare(_ index: Int) {
    guard active, index >= 0, index < items.count else { return }
    if buffers[index] != nil {
      if index == current, scheduled == nil { schedule(index) }
      return
    }
    if pending[index] != nil { return }
    nextRequest += 1
    let request = nextRequest
    let generation = self.generation
    let text = items[index]
    let rate = self.rate
    pending[index] = request
    synthQueue.async { [weak self] in
      guard let self else { return }
      let buffer: AVAudioPCMBuffer?
      var failure: Error?
      do {
        buffer = try self.synthesize(text, rate: rate)
      } catch {
        buffer = nil
        failure = error
      }
      DispatchQueue.main.async {
        guard generation == self.generation, self.pending[index] == request else { return }
        self.pending.removeValue(forKey: index)
        if let failure {
          NSLog("ReadAloud: item %d failed: %@", index, failure.localizedDescription)
        }
        if let buffer {
          self.buffers[index] = buffer
          if index == self.current, self.scheduled == nil { self.schedule(index) }
        } else if index == self.current, self.scheduled == nil {
          // Nothing to say (punctuation only) or it failed: go on to the next.
          self.played(index, generation: generation)
        }
      }
    }
  }

  private func prefetch(after index: Int) {
    var next = index + 1
    while next <= index + lookAhead, next < items.count {
      prepare(next)
      next += 1
    }
  }

  /// Synthesizes [text] on the synth queue into a buffer, or nil when there
  /// was nothing to say.
  private func synthesize(_ text: String, rate: Double) throws -> AVAudioPCMBuffer? {
    guard let synthesizer, let voice else { return nil }
    let url = try ReadAloudChannel.temporaryFile()
    defer { try? FileManager.default.removeItem(at: url) }
    try ReadAloudChannel.write(text, rate: rate, voice: voice, with: synthesizer, to: url)
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    let file = try AVAudioFile(forReading: url)
    guard file.length > 0,
      let buffer = AVAudioPCMBuffer(
        pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
    else { return nil }
    try file.read(into: buffer)
    return buffer
  }

  /// RHVoice writes a 24 kHz WAV of [text] at [url]; no file when there is
  /// nothing to say.
  private static func write(
    _ text: String, rate: Double, voice: RHSpeechSynthesisVoice,
    with synthesizer: RHSpeechSynthesizer, to url: URL
  ) throws {
    // RHSpeechUtterance(text:) wraps the text in <speak> as it is, so the
    // characters SSML gives a meaning to are escaped here.
    let escaped = text
      .replacingOccurrences(of: "&", with: "&amp;")
      .replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;")
    let utterance = RHSpeechUtterance(ssml: "<speak>\(escaped)</speak>")
    utterance.voice = voice
    utterance.rate = rate
    synthesizer.synthesizeInternal(utterance: utterance, toFileAtPath: url.path)
  }

  private static func temporaryFile() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
      "ReadAloud", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder.appendingPathComponent(UUID().uuidString + ".wav")
  }

  // MARK: - Playback

  private func schedule(_ index: Int) {
    guard let buffer = buffers[index] else { return }
    do {
      try startEngine(for: buffer.format)
    } catch {
      send("error", message: error.localizedDescription)
      halt()
      deactivate()
      return
    }
    scheduled = index
    let generation = self.generation
    player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
      DispatchQueue.main.async { self?.played(index, generation: generation) }
    }
    if !paused { player.play() }
    send("itemStarted", index: index)
    prefetch(after: index)
  }

  private func startEngine(for format: AVAudioFormat) throws {
    if connectedFormat != format {
      if engine.isRunning { player.stop() }
      engine.connect(player, to: engine.mainMixerNode, format: format)
      connectedFormat = format
    }
    if !engine.isRunning {
      engine.prepare()
      try engine.start()
    }
  }

  /// Item [index] has been heard to its end (or had nothing in it).
  private func played(_ index: Int, generation: Int) {
    guard active, generation == self.generation, index == current else { return }
    if scheduled == index { scheduled = nil }
    buffers.removeValue(forKey: index)
    let next = index + 1
    if next >= items.count {
      let finished = session
      halt()
      deactivate()
      send("finished", session: finished)
      return
    }
    current = next
    if !paused { prepare(next) }
  }

  /// Stops playback and forgets the reading; the audio session stays as it
  /// is, for a reading that follows at once.
  private func halt() {
    generation += 1
    player.stop()
    if engine.isRunning { engine.stop() }
    items = []
    buffers.removeAll()
    pending.removeAll()
    scheduled = nil
    active = false
    paused = false
    resumeAfterInterruption = false
    UIApplication.shared.isIdleTimerDisabled = false
  }

  /// Gives the audio back, so music that was playing before can carry on.
  private func deactivate() {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func send(_ type: String, index: Int? = nil, message: String? = nil, session: Int? = nil) {
    var event: [String: Any] = ["type": type, "session": session ?? self.session]
    if let index { event["index"] = index }
    if let message { event["message"] = message }
    #if DEBUG
      NSLog("ReadAloud: %@ %@", type, index.map(String.init) ?? "")
    #endif
    channel.invokeMethod("event", arguments: event)
  }

  // MARK: - The rest of the phone

  @objc private func audioInterrupted(_ note: Notification) {
    guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
      let type = AVAudioSession.InterruptionType(rawValue: raw)
    else { return }
    let options = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt).map(
      AVAudioSession.InterruptionOptions.init(rawValue:)) ?? []
    DispatchQueue.main.async { [weak self] in
      guard let self, self.active else { return }
      switch type {
      case .began:
        // The system has already silenced the engine.
        self.resumeAfterInterruption = !self.paused
        self.pause(notify: true)
      case .ended:
        if self.resumeAfterInterruption, options.contains(.shouldResume) {
          self.resumeAfterInterruption = false
          self.resume(notify: true)
        }
      @unknown default:
        break
      }
    }
  }

  @objc private func routeChanged(_ note: Notification) {
    guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
      AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable
    else { return }
    // Headphones unplugged: do not carry on out loud.
    DispatchQueue.main.async { [weak self] in self?.pause(notify: true) }
  }

  @objc private func enteredBackground(_ note: Notification) {
    pause(notify: true)
  }

  /// The audio system restarted: every audio object made before is dead, so
  /// the engine is made again, and the reading ends.
  @objc private func mediaServicesReset(_ note: Notification) {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      let wasActive = self.active
      self.halt()
      NotificationCenter.default.removeObserver(
        self, name: .AVAudioEngineConfigurationChange, object: self.engine)
      self.engine = AVAudioEngine()
      self.player = AVAudioPlayerNode()
      self.engine.attach(self.player)
      self.observe(self.engine)
      self.connectedFormat = nil
      if wasActive { self.send("error", message: "The audio system was reset.") }
    }
  }

  private func observe(_ engine: AVAudioEngine) {
    NotificationCenter.default.addObserver(
      self, selector: #selector(engineConfigurationChanged(_:)),
      name: .AVAudioEngineConfigurationChange, object: engine)
  }

  /// The output changed (a Bluetooth speaker came or went) and the system
  /// stopped the engine: the current item starts again on the new output.
  @objc private func engineConfigurationChanged(_ note: Notification) {
    DispatchQueue.main.async { [weak self] in
      guard let self, self.active else { return }
      // The buffers made so far are still good; only what was playing or
      // being made is started again.
      self.connectedFormat = nil
      self.generation += 1
      self.player.stop()
      self.scheduled = nil
      self.pending.removeAll()
      if !self.paused { self.prepare(self.current) }
    }
  }

  // MARK: - Debug

  #if DEBUG
    /// Writes [text] as a WAV at [path], relative to the app's tmp folder
    /// unless absolute, and answers with the absolute path. For checking the
    /// voice in the Simulator; not in release builds.
    private func synthesizeToFile(_ text: String, path: String, result: @escaping FlutterResult) {
      loadVoice { [weak self] voice in
        guard let self, let voice, let synthesizer = self.synthesizer else {
          result(FlutterError(code: "unavailable", message: "The voice did not load.", details: nil))
          return
        }
        let url =
          path.hasPrefix("/")
          ? URL(fileURLWithPath: path)
          : FileManager.default.temporaryDirectory.appendingPathComponent(path)
        let rate = self.rate
        self.synthQueue.async {
          do {
            try? FileManager.default.removeItem(at: url)
            try ReadAloudChannel.write(text, rate: rate, voice: voice, with: synthesizer, to: url)
            DispatchQueue.main.async { result(url.path) }
          } catch {
            DispatchQueue.main.async {
              result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
            }
          }
        }
      }
    }
  #endif
}
