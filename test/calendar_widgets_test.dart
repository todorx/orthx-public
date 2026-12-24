import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/models/calendar.dart';
import 'package:pravoslaven/screens/calendar/fasting.dart';
import 'package:pravoslaven/screens/discover_screen.dart';
import 'package:pravoslaven/services/app_preferences.dart';
import 'package:pravoslaven/theme/app_theme.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildAppTheme(darkTheme: false),
  home: Scaffold(body: child),
);

void main() {
  testWidgets('the fast opens in a sheet and closes again', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder:
              (context) => TextButton(
                onPressed:
                    () => showFastSheet(
                      context,
                      fastType: FastType.oilFast,
                      fastName: 'Божиќен Пост (Филипов)',
                    ),
                child: const Text('open'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Пост со масло'), findsOneWidget);
    expect(find.text('Божиќен Пост (Филипов)'), findsOneWidget);
    await tester.tap(find.text('Затвори'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('the slava note shows only where fish is not already allowed', (
    tester,
  ) async {
    Future<void> sheet(FastType type, {bool faithful = true}) async {
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            child: FastDetails(
              fastType: type,
              fastName: 'Божиќен Пост (Филипов)',
              faithfulRule: faithful,
            ),
          ),
        ),
      );
    }

    final note = find.textContaining('куќна слава');
    for (final type in [FastType.strictFast, FastType.oilFast]) {
      await sheet(type);
      expect(note, findsOneWidget, reason: '$type');
    }
    for (final type in [
      FastType.fishFast,
      FastType.dairyFast,
      FastType.noFast,
    ]) {
      await sheet(type);
      expect(note, findsNothing, reason: '$type');
    }
    // The monastic rule of the Typikon has no such blessing.
    await sheet(FastType.strictFast, faithful: false);
    expect(note, findsNothing);
  });

  testWidgets('a settings card reacts from anywhere on its row', (
    tester,
  ) async {
    bool? monastic;
    var notification = false;
    var pickedTime = false;
    var saints = false;

    var map = false;
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        DiscoverScreen(
          onOpenSaints: () => saints = true,
          onOpenHolySites: () => map = true,
          showAdditionalReadings: false,
          onShowAdditionalReadings: (_) {},
          monasticFasting: false,
          onMonasticFasting: (v) => monastic = v,
          notificationSettings: const DailyNotificationSettings(),
          onToggleNotification: (on) => notification = on,
          onPickNotificationTime: () => pickedTime = true,
        ),
      ),
    );
    await tester.tap(find.text('Монашки пост'));
    expect(monastic, isTrue);
    expect(find.text('Исклучено'), findsOneWidget);
    // The switch turns it on; the clock opens the time.
    await tester.tap(find.bySemanticsLabel('Дневно известување'));
    expect(notification, isTrue);
    await tester.tap(find.text('09:00'));
    expect(pickedTime, isTrue);
    await tester.tap(find.text('Светињи'));
    expect(map, isTrue);
    expect(saints, isFalse, reason: 'the saints card is hidden');
    expect(find.text('Верзија'), findsOneWidget);
    // The privacy policy is reachable inside the app (App Store review).
    expect(find.text('Политика за приватност'), findsOneWidget);
  });
}
