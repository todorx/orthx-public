import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/theme/app_icons.dart';
import 'package:pravoslaven/models/calendar.dart';
import 'package:pravoslaven/models/orthocal.dart';
import 'package:pravoslaven/screens/calendar/day_card.dart';
import 'package:pravoslaven/theme/mounted_icon.dart';
import 'package:pravoslaven/theme/typikon_sign.dart';
import 'package:pravoslaven/screens/calendar_screen.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/viewmodels/pravoslaven_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wednesday 11 November 2026: 29 October by the old style, tone 6, the 23rd
/// week after Pentecost.
OrthocalDay _wednesday([int? level]) => OrthocalDay(
  year: 2026,
  month: 10,
  day: 29,
  weekday: 3,
  tone: 6,
  feastLevel: level,
  pentecostWeek: 23,
  readings: [
    OrthocalReading(source: 'Epistle', display: '1 Thessalonians 4:1-12'),
    OrthocalReading(source: 'Gospel', display: 'Luke 11:42-46'),
  ],
);

Future<PravoslavenViewModel> _viewModel(
  WidgetTester tester, {
  OrthocalDay? Function()? day,
  DateTime? selected,
}) async {
  late PravoslavenViewModel vm;
  _ignoreMissingDatabase();
  await tester.runAsync(() async {
    vm = PravoslavenViewModel(
      loadDay: (y, m, d) async => (day ?? _wednesday)(),
    );
    // Let the constructor's own load finish before choosing the day.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    vm.selectDate(selected ?? DateTime(2026, 11, 11));
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  return vm;
}

Future<void> _pump(
  WidgetTester tester,
  PravoslavenViewModel vm, {
  void Function(String)? onBible,
  void Function(String)? onSaint,
  bool additional = false,
}) async {
  tester.view.physicalSize = const Size(390, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(darkTheme: false),
      home: Scaffold(
        body: CalendarScreen(
          viewModel: vm,
          now: DateTime(2026, 11, 11),
          showAdditionalReadings: additional,
          onNavigateToBible: onBible,
          onNavigateToSaint: onSaint,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

/// The view model reads the favourites from sqflite, which a widget test does
/// not have; it reports that and carries on, so the report is let through.
void _ignoreMissingDatabase() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exception.toString().contains('databaseFactory')) return;
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}

/// The faint cross at the top right of the red card.
final Finder _watermark = find.byWidgetPredicate(
  (w) => w is Opacity && w.opacity == 0.2,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('mk'));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('orthx/screen_protection'),
          (call) async => null,
        );
  });

  for (final (date, name) in [
    (DateTime(2026, 11, 21), 'Аранѓеловден'),
    (DateTime(2026, 12, 8), 'Климент'),
  ]) {
    testWidgets('the day card mounts an icon on $name', (tester) async {
      final handle = tester.ensureSemantics();
      final vm = await _viewModel(tester, selected: date);
      await _pump(tester, vm);
      expect(find.byType(MountedIcon), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(MountedIcon)).label,
        contains('Икона: '),
      );
      // The watermark cross gives way to the icon.
      expect(_watermark, findsNothing);
      handle.dispose();
    });
  }

  testWidgets('the day card has no icon on an ordinary day', (tester) async {
    final vm = await _viewModel(tester, selected: DateTime(2026, 11, 11));
    await _pump(tester, vm);
    expect(find.byType(MountedIcon), findsNothing);
    expect(_watermark, findsOneWidget);
  });

  testWidgets('a great feast has the great-feast sign on the card', (
    tester,
  ) async {
    // Воведение, 4 December 2026.
    final vm = await _viewModel(tester, selected: DateTime(2026, 12, 4));
    await _pump(tester, vm);
    final sign = tester.widget<TypikonSign>(find.byType(TypikonSign));
    expect(sign.rank, TypikonRank.greatFeast);
    // The card is red in every theme, so the sign is white.
    expect(sign.color, Colors.white);
  });

  testWidgets('no sign on a day that is not a great feast, whatever the '
      "lectionary's rank", (tester) async {
    // The lectionary's level 8 (a feast of the Lord) on an ordinary
    // Wednesday: the app takes no rank from the lectionary.
    final vm = await _viewModel(tester, day: () => _wednesday(8));
    await _pump(tester, vm);
    expect(find.byType(TypikonSign), findsNothing);
  });

  testWidgets(
    'fasting badge shows fish icon only for fishFast, not for oil or strict fast',
    (tester) async {
      Future<IconData> iconFor(FastType type) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(darkTheme: false),
            home: Scaffold(
              body: DayCard(
                oldStyleDate: '4 декември по стар стил',
                headline: 'Светата великомаченичка Варвара',
                moreLines: const [],
                chips: const ['Глас 3'],
                fastType: type,
                onFastTap: () {},
              ),
            ),
          ),
        );
        final icons = tester
            .widgetList<Icon>(find.byType(Icon))
            .map((i) => i.icon!)
            .where((i) => i != Icons.chevron_right)
            .toList();
        expect(icons, hasLength(1), reason: type.name);
        return icons.single;
      }

      expect(await iconFor(FastType.noFast), AppIcons.fastNone);
      expect(await iconFor(FastType.fishFast), AppIcons.fastFish);
      expect(await iconFor(FastType.oilFast), isNot(AppIcons.fastFish));
      expect(
        await iconFor(FastType.strictFast),
        isNot(AppIcons.fastFish),
      );
      expect(await iconFor(FastType.dairyFast), isNot(AppIcons.fastFish));
    },
  );
}
