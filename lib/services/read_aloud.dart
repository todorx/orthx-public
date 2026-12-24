import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_error.dart';
import 'app_preferences.dart';

export 'read_aloud_text.dart';

/// What the reader is doing.
enum ReadAloudState { idle, playing, paused }

/// Reads the prayers, troparia, lives and the Bible aloud with the Macedonian
/// voice Suze, which runs on the RHVoice engine built into the app
/// (ios/Runner/ReadAloudChannel.swift on iOS, ReadAloudChannel.kt under
/// android/ on Android). Nothing is downloaded and nothing leaves the phone.
///
/// One instance serves the whole app, so two screens never talk over each
/// other: a screen starts a reading as its [owner], the reading before it
/// stops, and only the owner's listen button and bar show it. A text is a
/// list of utterances (a verse, a sentence of a prayer), which the native
/// side plays one after another; [index] is the one being heard, and the bar
/// steps back and forth between them.
///
/// Where there is no voice (the web, desktop), [isAvailable] stays false and
/// the listen buttons are not shown.
class ReadAloud extends ChangeNotifier {
  ReadAloud._({MethodChannel? channel, bool? supported})
    : _channel = channel ?? const MethodChannel('pravoslaven/read_aloud'),
      _supported =
          supported ??
          (!kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.iOS ||
                  defaultTargetPlatform == TargetPlatform.android)) {
    _channel.setMethodCallHandler(_onNativeCall);
  }

  /// A reader on [channel], as on a phone unless [supported] says otherwise.
  @visibleForTesting
  factory ReadAloud.forTesting({
    required MethodChannel channel,
    bool supported = true,
  }) => ReadAloud._(channel: channel, supported: supported);

  static ReadAloud? _instance;
  static ReadAloud get instance => _instance ??= ReadAloud._();

  /// Puts [reader] in place of the app's reader; null puts a new one back.
  @visibleForTesting
  static set instance(ReadAloud? reader) => _instance = reader;

  /// The speeds offered, slowest first, with their names.
  static const List<(double, String)> speeds = [
    (0.75, 'Бавно'),
    (1.0, 'Нормално'),
    (1.25, 'Побрзо'),
    (1.5, 'Брзо'),
  ];

  static String speedName(double rate) =>
      speeds.firstWhere((s) => s.$1 == rate, orElse: () => speeds[1]).$2;

  final MethodChannel _channel;
  final bool _supported;

  /// Whether this platform has a voice at all (iOS and Android).
  bool get isSupported => _supported;

  bool _available = false;

  /// Whether the voice loaded and text can be read.
  bool get isAvailable => _available;

  /// Whether the reader wants the listen buttons; settable in Пристапност.
  final ValueNotifier<bool> enabled = ValueNotifier(true);

  /// Whether listen buttons are shown: the voice is there and not turned off.
  bool get showsButtons => _available && enabled.value;

  double _rate = 1.0;
  double get rate => _rate;

  ReadAloudState _state = ReadAloudState.idle;
  ReadAloudState get state => _state;

  Object? _owner;

  /// Who started the reading in progress, or null when idle.
  Object? get owner => _state == ReadAloudState.idle ? null : _owner;

  List<String> _items = const [];
  List<String> get items => _items;

  int? _index;

  /// The utterance being heard, or null when idle.
  int? get index => _state == ReadAloudState.idle ? null : _index;

  VoidCallback? _onFinished;
  ValueChanged<int>? _onItem;

  /// Numbers each reading, so news of one already left behind is ignored.
  int _session = 0;

  Future<void>? _setUp;

  /// Whether [owner] is the one reading (or paused).
  bool isReading(Object owner) => this.owner == owner;

  /// Reads the saved choices and asks the native side for the voice. Safe to
  /// call more than once; later calls wait for the first.
  Future<void> ensureReady() => _setUp ??= _initialize();

  Future<void> _initialize() async {
    try {
      enabled.value = await AppPreferences.readAloudEnabled();
      _rate = await AppPreferences.readAloudRate();
    } catch (e, stack) {
      reportAppError(e, stack, context: 'ReadAloud preferences');
    }
    if (_supported) {
      try {
        _available = await _channel.invokeMethod<bool>('isAvailable') ?? false;
      } on MissingPluginException {
        _available = false;
      } catch (e, stack) {
        _available = false;
        reportAppError(e, stack, context: 'ReadAloud isAvailable');
      }
    }
    notifyListeners();
  }

  /// Reads [items] from [start], as [owner], stopping whatever was being
  /// read. [onItem] hears of each utterance as it starts; [onFinished] is
  /// called when the last one has been read (not when stopped).
  Future<void> speak(
    Object owner,
    List<String> items, {
    int start = 0,
    ValueChanged<int>? onItem,
    VoidCallback? onFinished,
  }) async {
    await ensureReady();
    // Kept as given, blanks too: a caller may count on item i being its
    // verse i. The native side skips an utterance with nothing to say.
    final spoken = List<String>.unmodifiable(items);
    if (!_available || spoken.isEmpty) return;
    final session = ++_session;
    _owner = owner;
    _items = spoken;
    _index = start.clamp(0, spoken.length - 1);
    _onItem = onItem;
    _onFinished = onFinished;
    _setState(ReadAloudState.playing);
    try {
      await _channel.invokeMethod<void>('speak', {
        'items': spoken,
        'startIndex': _index,
        'rate': _rate,
        'session': session,
      });
    } catch (e, stack) {
      reportAppError(e, stack, context: 'ReadAloud speak');
      if (session == _session) _end();
    }
  }

  /// Reads on from utterance [index] of the current text.
  Future<void> jumpTo(int index) async {
    final owner = this.owner;
    if (owner == null || index < 0 || index >= _items.length) return;
    await speak(
      owner,
      _items,
      start: index,
      onItem: _onItem,
      onFinished: _onFinished,
    );
  }

  /// The next utterance; past the last one, the text counts as finished.
  Future<void> next() async {
    final at = index;
    if (at == null) return;
    if (at + 1 < _items.length) return jumpTo(at + 1);
    final finished = _onFinished;
    await stop();
    finished?.call();
  }

  /// The utterance before; the first one again from its start.
  Future<void> previous() async {
    final at = index;
    if (at == null) return;
    await jumpTo(at > 0 ? at - 1 : 0);
  }

  Future<void> pause() async {
    if (_state != ReadAloudState.playing) return;
    _setState(ReadAloudState.paused);
    await _invoke('pause');
  }

  Future<void> resume() async {
    if (_state != ReadAloudState.paused) return;
    _setState(ReadAloudState.playing);
    await _invoke('resume');
  }

  /// Stops reading. The owner's [speak] callbacks are not called.
  Future<void> stop() async {
    if (_state == ReadAloudState.idle) return;
    _session++;
    _end();
    await _invoke('stop');
  }

  /// Stops reading if [owner] is the one reading: for a page that closes.
  Future<void> stopFor(Object owner) async {
    if (isReading(owner)) await stop();
  }

  /// A new speed, kept for next time; a reading in progress takes it from
  /// its next utterance.
  Future<void> setRate(double rate) async {
    if (rate == _rate) return;
    _rate = rate;
    notifyListeners();
    if (_state != ReadAloudState.idle) await _invoke('setRate', {'rate': rate});
    try {
      await AppPreferences.setReadAloudRate(rate);
    } catch (e, stack) {
      reportAppError(e, stack, context: 'ReadAloud rate');
    }
  }

  /// The next speed in [speeds], back to the slowest after the fastest.
  Future<void> cycleRate() {
    final at = speeds.indexWhere((s) => s.$1 == _rate);
    return setRate(speeds[(at + 1) % speeds.length].$1);
  }

  /// Shows or hides the listen buttons; hiding them stops any reading.
  Future<void> setEnabled(bool on) async {
    enabled.value = on;
    notifyListeners();
    if (!on) await stop();
    try {
      await AppPreferences.setReadAloudEnabled(on);
    } catch (e, stack) {
      reportAppError(e, stack, context: 'ReadAloud enabled');
    }
  }

  /// Writes [text] to a WAV file, in debug builds only, to check the voice.
  /// Answers with the file's path.
  Future<String?> debugSynthesizeToFile(String text, String path) async {
    if (!kDebugMode) return null;
    return _channel.invokeMethod<String>('synthesizeToFile', {
      'text': text,
      'path': path,
    });
  }

  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      // Nothing native to tell.
    } catch (e, stack) {
      reportAppError(e, stack, context: 'ReadAloud $method');
    }
  }

  Future<Object?> _onNativeCall(MethodCall call) async {
    if (call.method != 'event') return null;
    final event = Map<Object?, Object?>.from(call.arguments as Map);
    if (event['session'] != _session || _state == ReadAloudState.idle) {
      return null;
    }
    switch (event['type']) {
      case 'itemStarted':
        final at = event['index'];
        if (at is int && at >= 0 && at < _items.length) {
          _index = at;
          notifyListeners();
          _onItem?.call(at);
        }
      case 'paused':
        _setState(ReadAloudState.paused);
      case 'resumed':
        _setState(ReadAloudState.playing);
      case 'finished':
        final finished = _onFinished;
        _end();
        finished?.call();
      case 'stopped':
        _end();
      case 'error':
        reportAppError(
          StateError('${event['message']}'),
          StackTrace.current,
          context: 'ReadAloud native',
        );
        _end();
    }
    return null;
  }

  void _setState(ReadAloudState state) {
    if (_state == state) return;
    _state = state;
    notifyListeners();
  }

  void _end() {
    _onItem = null;
    _onFinished = null;
    _items = const [];
    _index = null;
    _owner = null;
    _state = ReadAloudState.idle;
    notifyListeners();
  }
}
