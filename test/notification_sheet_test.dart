import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/screens/notification_settings_flow.dart';
import 'package:pravoslaven/services/app_preferences.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/app_widgets.dart';

void main() {
  group('the time sheet', () {
    late List<DailyNotificationSettings> saved;
    DailyNotificationSettings? result;

    setUp(() {
      saved = [];
      result = null;
    });

    Future<void> open(
      WidgetTester tester,
      DailyNotificationSettings current,
    ) async {
      tester.view.physicalSize = const Size(430, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(darkTheme: false),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed: () async {
                      result = await showAppSheet<DailyNotificationSettings>(
                        context: context,
                        builder:
                            (_) => DailyNotificationSheet(
                              current: current,
                              preview:
                                  (_) async => (
                                    title: 'Свети Козма и Дамјан',
                                    body: 'Нема пост',
                                  ),
                              save: (s) async => saved.add(s),
                            ),
                      );
                    },
                    child: const Text('open'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    const on = DailyNotificationSettings(enabled: true, hour: 8, minute: 30);
    const off = DailyNotificationSettings(enabled: false, hour: 9, minute: 0);

    testWidgets('shows the quick hours, the wheel and tomorrow', (
      tester,
    ) async {
      await open(tester, on);
      expect(find.text('Време на известувањето'), findsOneWidget);
      expect(find.byType(CupertinoDatePicker), findsOneWidget);
      for (final t in ['07:00', '08:00', '09:00', '20:00']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('Утре во 08:30 ќе стигне:'), findsOneWidget);
      expect(find.text('Свети Козма и Дамјан'), findsOneWidget);
    });

    testWidgets('a quick hour and Зачувај save the time, on stays on', (
      tester,
    ) async {
      await open(tester, on);
      await tester.tap(find.text('07:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Зачувај'));
      await tester.pumpAndSettle();
      expect(saved.single.enabled, isTrue);
      expect((saved.single.hour, saved.single.minute), (7, 0));
      expect(result?.hour, 7);
      expect(find.text('Време на известувањето'), findsNothing);
    });

    testWidgets('choosing a time does not switch it on', (tester) async {
      await open(tester, off);
      expect(
        find.text('Кога е вклучено, утре во 09:00 би стигнало:'),
        findsOneWidget,
      );
      await tester.tap(find.text('20:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Зачувај'));
      await tester.pumpAndSettle();
      expect(saved.single.enabled, isFalse);
      expect(saved.single.hour, 20);
    });

    testWidgets('Откажи changes nothing', (tester) async {
      await open(tester, on);
      await tester.tap(find.text('Откажи'));
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
      expect(result, isNull);
    });
  });

  group('the switch', () {
    Future<(DailyNotificationSettings?, int, List<DailyNotificationSettings>)>
    toggle(
      WidgetTester tester,
      DailyNotificationSettings current,
      bool to, {
      required bool grant,
    }) async {
      var asked = 0;
      final saved = <DailyNotificationSettings>[];
      DailyNotificationSettings? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(darkTheme: false),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed: () async {
                      result = await setDailyNotificationEnabled(
                        context,
                        current,
                        to,
                        requestPermission: () async {
                          asked++;
                          return grant;
                        },
                        save: (s) async => saved.add(s),
                      );
                    },
                    child: const Text('toggle'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('toggle'));
      await tester.pumpAndSettle();
      return (result, asked, saved);
    }

    const off = DailyNotificationSettings(enabled: false, hour: 9, minute: 0);
    const on = DailyNotificationSettings(enabled: true, hour: 9, minute: 0);

    testWidgets('on asks permission once and saves', (tester) async {
      final (result, asked, saved) = await toggle(
        tester,
        off,
        true,
        grant: true,
      );
      expect(asked, 1);
      expect(saved.single.enabled, isTrue);
      expect(result?.enabled, isTrue);
    });

    testWidgets('refused, it stays off and says where to allow it', (
      tester,
    ) async {
      final (result, asked, saved) = await toggle(
        tester,
        off,
        true,
        grant: false,
      );
      expect(asked, 1);
      expect(saved, isEmpty);
      expect(result, isNull);
      expect(find.text('Поставки'), findsOneWidget);
    });

    testWidgets('off saves without asking', (tester) async {
      final (result, asked, saved) = await toggle(
        tester,
        on,
        false,
        grant: true,
      );
      expect(asked, 0);
      expect(saved.single.enabled, isFalse);
      expect(result?.enabled, isFalse);
    });
  });
}
