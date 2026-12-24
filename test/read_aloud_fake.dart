import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/services/read_aloud.dart';

/// The native side of read-aloud, faked on a method channel of its own: it
/// records every call and lets a test send the events the Swift side sends.
class FakeNative {
  FakeNative({this.supported = true, String name = 'test/read_aloud'})
    : channel = MethodChannel(name) {
    _messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'isAvailable') return available;
      return null;
    });
  }

  final bool supported;
  final MethodChannel channel;
  final List<MethodCall> calls = [];

  /// What isAvailable answers.
  bool available = true;

  ReadAloud? _reader;

  static TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// A reader talking to this fake.
  ReadAloud reader() =>
      _reader ??= ReadAloud.forTesting(channel: channel, supported: supported);

  /// The last call of [method].
  MethodCall last(String method) => calls.lastWhere((c) => c.method == method);

  /// The native side reports [type], for the reading now in progress unless
  /// [session] names another.
  Future<void> event(
    String type, {
    int? index,
    int? session,
    String? message,
  }) async {
    final speaks = calls.where((c) => c.method == 'speak');
    final current =
        speaks.isEmpty ? 0 : (speaks.last.arguments as Map)['session'] as int;
    final data = const StandardMethodCodec().encodeMethodCall(
      MethodCall('event', {
        'type': type,
        'session': session ?? current,
        if (index != null) 'index': index,
        if (message != null) 'message': message,
      }),
    );
    await _messenger.handlePlatformMessage(channel.name, data, (_) {});
  }

  void dispose() => _messenger.setMockMethodCallHandler(channel, null);
}
