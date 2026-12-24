import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/screens/onboarding_screen.dart';
import 'package:pravoslaven/services/app_preferences.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/app_widgets.dart';
import 'package:pravoslaven/theme/readable_width.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Harness {
  var done = false;
  var asked = 0;
  var scheduled = 0;
  bool grant = true;

  Widget app() => MaterialApp(
    theme: buildAppTheme(darkTheme: false),
    home: OnboardingScreen(
      onDone: () => done = true,
      requestPermission: () async {
        asked++;
        return grant;
      },
      schedule: () async => scheduled++,
    ),
  );
}

Future<_Harness> _open(WidgetTester tester, {bool grant = true}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  // Reduced motion: no looping rings, so the tests can settle.
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final h = _Harness()..grant = grant;
  await tester.pumpWidget(h.app());
  await tester.pumpAndSettle();
  return h;
}

/// Scrolls to [text] first: the test font is wider than the real one, so the
/// content is taller than the screen here and scrolls.
Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
}

Future<void> _toLastStep(WidgetTester tester) async {
  await _tap(tester, 'Продолжи');
  await tester.pumpAndSettle();
  await _tap(tester, 'Продолжи');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('three steps, and notifications are asked on the last only', (
    tester,
  ) async {
    final h = await _open(tester);

    expect(find.text('Кандило'), findsOneWidget);
    expect(find.text('Прескокни'), findsOneWidget);
    expect(find.text('Вклучи известувања'), findsNothing);

    await _tap(tester, 'Продолжи');
    await tester.pumpAndSettle();
    expect(find.text('Сè на едно место, и без интернет'), findsOneWidget);
    expect(find.text('Денот во Црквата'), findsOneWidget);
    expect(find.text('Свето Писмо и молитвеник'), findsOneWidget);
    expect(find.text('Светињи'), findsOneWidget);
    expect(h.asked, 0);

    await _tap(tester, 'Продолжи');
    await tester.pumpAndSettle();
    expect(find.text('Секое утро, денот во Црквата'), findsOneWidget);
    expect(find.text('Во колку часот?'), findsOneWidget);
    for (final t in ['07:00', '08:00', '09:00', '10:00']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('Вклучи известувања'), findsOneWidget);
    expect(find.text('Не сега'), findsOneWidget);
    expect(h.asked, 0);
    expect(h.done, isFalse);
  });

  testWidgets(
    '"Вклучи известувања" asks, saves the chosen hour and schedules',
    (tester) async {
      final h = await _open(tester);
      await _toLastStep(tester);

      // 09:00 is preselected; take 10:00.
      await _tap(tester, '10:00');
      await tester.pumpAndSettle();
      await _tap(tester, 'Вклучи известувања');
      await tester.pumpAndSettle();

      expect(h.asked, 1);
      expect(h.scheduled, 1);
      expect(h.done, isTrue);
      final saved = await AppPreferences.loadNotificationSettings();
      expect(saved.enabled, isTrue);
      expect(saved.hour, 10);
      expect(saved.minute, 0);
      expect(await AppPreferences.isOnboarded(), isTrue);
    },
  );

  testWidgets('09:00 is the hour when none is picked', (tester) async {
    final h = await _open(tester);
    await _toLastStep(tester);
    await _tap(tester, 'Вклучи известувања');
    await tester.pumpAndSettle();
    expect((await AppPreferences.loadNotificationSettings()).hour, 9);
    expect(h.done, isTrue);
  });

  testWidgets('a refused permission leaves the notification off and still '
      'opens the app', (tester) async {
    final h = await _open(tester, grant: false);
    await _toLastStep(tester);
    await _tap(tester, 'Вклучи известувања');
    await tester.pumpAndSettle();

    expect(h.asked, 1);
    expect(h.scheduled, 0);
    expect(h.done, isTrue);
    expect((await AppPreferences.loadNotificationSettings()).enabled, isFalse);
    expect(await AppPreferences.isOnboarded(), isTrue);
  });

  testWidgets('"Прескокни" opens the app without asking for anything', (
    tester,
  ) async {
    final h = await _open(tester);
    await _tap(tester, 'Прескокни');
    await tester.pumpAndSettle();

    expect(h.done, isTrue);
    expect(h.asked, 0);
    expect(h.scheduled, 0);
    expect(await AppPreferences.isOnboarded(), isTrue);
    expect((await AppPreferences.loadNotificationSettings()).enabled, isFalse);
  });

  testWidgets('"Не сега" on the last step does the same', (tester) async {
    final h = await _open(tester);
    await _toLastStep(tester);
    await _tap(tester, 'Не сега');
    await tester.pumpAndSettle();

    expect(h.done, isTrue);
    expect(h.asked, 0);
    expect((await AppPreferences.loadNotificationSettings()).enabled, isFalse);
  });

  testWidgets('the text-size chooser is no longer on the welcome', (
    tester,
  ) async {
    await _open(tester);
    await _toLastStep(tester);
    expect(find.text('Големина на текстот'), findsNothing);
    expect(find.bySemanticsLabel('Текст: Најголем'), findsNothing);
  });

  testWidgets('the removed Android alarms note no longer appears on Android', (
    tester,
  ) async {
    const note = 'Аларми и потсетници';
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await _open(tester);
      await _toLastStep(tester);
      expect(find.textContaining(note), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('and not on iOS', (tester) async {
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await _open(tester);
      await _toLastStep(tester);
      expect(find.textContaining('Аларми и потсетници'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('on a tablet, onboarding keeps its controls within ReadableWidth', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(_Harness().app());
    await tester.pumpAndSettle();

    final buttonWidth = tester.getSize(find.byType(PillButton)).width;
    expect(buttonWidth, lessThanOrEqualTo(ReadableWidth.maxWidth));
  });

  testWidgets('onboarding uses light status bar icons over the dark fresco', (
    tester,
  ) async {
    await _open(tester);
    final regions = tester.widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );
    expect(
      regions.any((r) => r.value == SystemUiOverlayStyle.light),
      isTrue,
      reason: 'Onboarding needs light status bar icons on its dark fresco',
    );
  });

  testWidgets('the steps and the chosen hour are announced', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    expect(find.bySemanticsLabel('Чекор 1 од 3'), findsOneWidget);
    await _toLastStep(tester);
    expect(find.bySemanticsLabel('Чекор 3 од 3'), findsOneWidget);
    // The step's text scrolls above the pinned buttons, and the test font is
    // wider than the real one, so scroll the chip into view first, as a screen
    // reader does when it focuses it.
    await tester.ensureVisible(find.text('10:00'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('10:00')),
      matchesSemantics(
        label: '10:00',
        isButton: true,
        hasSelectedState: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('at 200% text the buttons stay in view, under the cross', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester);

    // The page is 844 high. Both buttons are on it without scrolling, and the
    // text starts below the cross (15 + 64 from the top), not under it.
    expect(
      tester.getRect(find.text('Продолжи')).bottom,
      lessThanOrEqualTo(844),
    );
    expect(
      tester.getRect(find.text('Прескокни')).bottom,
      lessThanOrEqualTo(844),
    );
    expect(
      tester.getRect(find.text('ДОБРЕДОЈДОВТЕ')).top,
      greaterThanOrEqualTo(15 + 64),
    );
  });

  testWidgets('with animation on, the last step settles after its entrances', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_Harness().app());
    await tester.pump(const Duration(seconds: 2));
    await _tap(tester, 'Продолжи');
    await tester.pump(const Duration(seconds: 1));
    await _tap(tester, 'Продолжи');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Секое утро, денот во Црквата'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'someone who already had the notification on skips the welcome',
    () async {
      SharedPreferences.setMockInitialValues({
        'daily_notification_enabled': true,
      });
      expect(await AppPreferences.isOnboarded(), isTrue);
    },
  );
}
