import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/app_features.dart';
import 'package:pravoslaven/screens/home_shell.dart';
import 'package:pravoslaven/services/screen_protection.dart';

/// The Bible text may be shown only while capture protection is on. The tab
/// bar changed from four tabs to five; this holds the protection to the tab
/// the Bible is now at, and to lifting it only while the map covers it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <Object?>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('orthx/screen_protection'),
          (call) async {
            calls.add(call.arguments);
            return null;
          },
        );
  });

  test('protection follows the Bible tab and no other', () async {
    final bible = bibleTabIndex!;
    final protection = BibleTabProtection();
    addTearDown(protection.dispose);

    for (var i = 0; i < kAllTabLabels.length; i++) {
      protection.onTab(i);
      expect(protection.isHeld, i == bible, reason: 'tab $i');
      expect(ScreenProtection.isProtected, i == bible, reason: 'tab $i');
    }
    // The Bible tab is the third; the Откриј tab is the last, not the Bible.
    expect(visibleTabs(kAllTabLabels)[bible], 'Библија');
    expect(visibleTabs(kAllTabLabels)[discoverTabIndex], 'Откриј');
  });

  test('returning to the Bible tab protects it again, once', () async {
    final protection = BibleTabProtection();
    addTearDown(protection.dispose);
    protection.onTab(bibleTabIndex!);
    protection.onTab(bibleTabIndex!);
    protection.onTab(todayTabIndex);
    protection.onTab(bibleTabIndex!);
    expect(ScreenProtection.isProtected, isTrue);
    protection.onTab(discoverTabIndex);
    expect(ScreenProtection.isProtected, isFalse);
  });

  test('the map lifts the protection while it covers the Bible tab', () async {
    final protection = BibleTabProtection();
    addTearDown(protection.dispose);
    protection.onTab(bibleTabIndex!);

    await protection.liftWhile(() async {
      expect(ScreenProtection.isProtected, isFalse);
    });

    expect(ScreenProtection.isProtected, isTrue);
  });

  test('lifting does nothing, and restores nothing, on another tab', () async {
    final protection = BibleTabProtection();
    addTearDown(protection.dispose);
    protection.onTab(discoverTabIndex);
    await protection.liftWhile(() async {});
    expect(ScreenProtection.isProtected, isFalse);
  });

  test('protection is put back even if what was pushed throws', () async {
    final protection = BibleTabProtection();
    addTearDown(protection.dispose);
    protection.onTab(bibleTabIndex!);
    await expectLater(
      protection.liftWhile<void>(() async => throw StateError('route failed')),
      throwsStateError,
    );
    expect(ScreenProtection.isProtected, isTrue);
  });

  test('disposing the shell releases it', () {
    final protection = BibleTabProtection()..onTab(bibleTabIndex!);
    protection.dispose();
    expect(ScreenProtection.isProtected, isFalse);
  });
}
