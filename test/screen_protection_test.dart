import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/services/screen_protection.dart';

/// Opening the Bible from a reading dialog acquires for the tab before the
/// closing dialog releases. If the count is wrong, that release switches
/// protection off while the Bible is on screen — and nothing looks broken.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('protection stays on until the last holder releases', () async {
    final calls = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('orthx/screen_protection'),
          (call) async {
            expect(call.method, 'setProtected');
            calls.add(call.arguments);
            return null;
          },
        );

    ScreenProtection.acquire(); // reading dialog opens
    ScreenProtection.acquire(); // "Отвори во Библија" switches to the tab
    ScreenProtection.release(); // dialog finishes closing
    expect(ScreenProtection.isProtected, isTrue);

    ScreenProtection.release(); // user leaves the Bible tab
    expect(ScreenProtection.isProtected, isFalse);

    await Future<void>.delayed(Duration.zero);
    expect(calls, [true, false]);
  });
}
