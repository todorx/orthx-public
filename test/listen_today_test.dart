import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/models/calendar.dart';
import 'package:pravoslaven/models/orthocal.dart';
import 'package:pravoslaven/screens/calendar/spoken_day.dart';
import 'package:pravoslaven/screens/calendar_screen.dart';
import 'package:pravoslaven/services/read_aloud.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/viewmodels/pravoslaven_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'read_aloud_fake.dart';

const _hymn = (
  name: 'Свети Јован Златоуст',
  troparion:
      'Од твоите усти како огнен сјај. Благодатта ја просветли вселената.',
  kontakion: 'Ти си ни дал небесна благодат.',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('mk'));

  group('spokenReference', () {
    test('names the epistle, the chapter and the verses', () {
      expect(
        spokenReference('2 Corinthians 11.1-6'),
        'Втора посланица до Коринтјаните, глава 11, стихови 1 до 6',
      );
    });

    test('says a Gospel by the evangelist', () {
      expect(
        spokenReference('Luke 11:42-46'),
        'Евангелие по Лука, глава 11, стихови 42 до 46',
      );
    });

    test('joins stretches of one chapter and of several with и', () {
      expect(
        spokenReference('Матеј 10:32-33, 37-38; 19:27-30'),
        'Евангелие по Матеј, глава 10, стихови 32 до 33 и 37 до 38 '
        'и глава 19, стихови 27 до 30',
      );
    });

    test('a single verse is a стих, a stretch across chapters is spelled', () {
      expect(
        spokenReference('John 3.16'),
        'Евангелие по Јован, глава 3, стих 16',
      );
      expect(
        spokenReference('Hebrews 12.28-13.8'),
        'Посланица до Евреите, од глава 12, стих 28 до глава 13, стих 8',
      );
    });

    test('a whole chapter, a psalm and a book of one chapter', () {
      expect(spokenReference('Genesis 1'), 'Битие, глава 1');
      expect(spokenReference('Псалми 50'), 'Псалм 50');
      expect(
        spokenReference('Jude 1-10'),
        'Соборна посланица на апостол Јуда, стихови 1 до 10',
      );
    });

    test('a composite reading is read as written, nothing for none', () {
      expect(
        spokenReference('Composite 15 - Exodus 33.11-23; 34.4-6'),
        startsWith('Составно читање'),
      );
      expect(spokenReference(null), '');
      expect(spokenReference(' '), '');
    });
  });

  group('spokenDay', () {
    test('Saturday 14 November 2026: date, day, fast, readings, hymns', () {
      final items = spokenDay(
        date: DateTime(2026, 11, 14),
        today: DateTime(2026, 11, 14),
        oldStyleDate: '1 ноември по стар стил',
        headings: const ['Свети Козма и Дамјан'],
        chips: const ['Глас 6', '23. седмица по Педесетница'],
        fastType: FastType.fishFast,
        fastName: 'Божиќен пост',
        readings: const [
          (label: 'Апостол', display: '2 Corinthians 11.1-6'),
          (label: 'Евангелие', display: 'Luke 11:42-46'),
        ],
        hymns: const [_hymn],
      );
      expect(items.take(7).toList(), [
        'Сабота, 14 ноември.',
        '1 ноември по стар стил.',
        'Свети Козма и Дамјан.',
        'Глас 6. 23. седмица по Педесетница.',
        'Пост со риба.',
        'Божиќен пост.',
        FastType.fishFast.description,
      ]);
      expect(items.skip(7).take(2).toList(), [
        'Апостол: Втора посланица до Коринтјаните, глава 11, стихови 1 до 6.',
        'Евангелие по Лука, глава 11, стихови 42 до 46.',
      ]);
      expect(items.skip(9).toList(), [
        'Тропари на денот.',
        'Свети Јован Златоуст.',
        'Тропар.',
        'Од твоите усти како огнен сјај.',
        'Благодатта ја просветли вселената.',
        'Кондак.',
        'Ти си ни дал небесна благодат.',
      ]);
    });

    test('Friday 4 December 2026, a feast with a described reading', () {
      final items = spokenDay(
        date: DateTime(2026, 12, 4),
        today: DateTime(2025, 11, 14),
        oldStyleDate: '21 ноември по стар стил',
        headings: const [
          'Воведение на Пресвета Богородица',
          'Свети Архангел Михаил',
        ],
        chips: const [],
        fastType: FastType.oilFast,
        fastName: '',
        readings: const [
          (label: 'Евангелие · Воведение', display: 'Luke 10.38-42'),
          (label: 'Апостол · Воведение', display: 'Hebrews 9.1-7'),
        ],
        hymns: const [],
      );
      // The Gospel's book already says "Евангелие": it is not said twice.
      expect(
        items,
        contains('Воведение: Евангелие по Лука, глава 10, стихови 38 до 42.'),
      );
      expect(items.where((i) => i.contains('Евангелие: Евангелие')), isEmpty);
      expect(items.first, 'Петок, 4 декември 2026.');
      expect(items[1], '21 ноември по стар стил.');
      expect(items.sublist(2, 4), [
        'Воведение на Пресвета Богородица.',
        'Свети Архангел Михаил.',
      ]);
      expect(items[4], 'Пост со масло.');
      expect(items[5], FastType.oilFast.description);
      expect(
        items.last,
        'Апостол, Воведение: Посланица до Евреите, глава 9, стихови 1 до 7.',
      );
      expect(items, isNot(contains('Тропари на денот.')));
    });
  });

  group('the Денес tab', () {
    late FakeNative native;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      native = FakeNative();
      ReadAloud.instance = native.reader();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('orthx/screen_protection'),
            (call) async => null,
          );
    });

    tearDown(() {
      native.dispose();
      ReadAloud.instance = null;
    });

    Future<PravoslavenViewModel> pump(WidgetTester tester) async {
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exception.toString().contains('databaseFactory')) return;
        previous?.call(details);
      };
      addTearDown(() => FlutterError.onError = previous);
      late PravoslavenViewModel vm;
      await tester.runAsync(() async {
        vm = PravoslavenViewModel(
          loadDay:
              (y, m, d) async => const OrthocalDay(
                year: 2026,
                month: 11,
                day: 1,
                weekday: 6,
                tone: 6,
                pentecostWeek: 23,
                readings: [
                  OrthocalReading(
                    source: 'Epistle',
                    display: '2 Corinthians 11.1-6',
                  ),
                  OrthocalReading(source: 'Gospel', display: 'Luke 11:42-46'),
                ],
              ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
        vm.selectDate(DateTime(2026, 11, 14));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await ReadAloud.instance.ensureReady();
      tester.view.physicalSize = const Size(390, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(darkTheme: false),
          home: Scaffold(
            body: CalendarScreen(viewModel: vm, now: DateTime(2026, 11, 14)),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      return vm;
    }

    const label = 'Слушај го денешниот ден на глас';

    testWidgets('the button shows when reading aloud is on, not when off', (
      tester,
    ) async {
      await pump(tester);
      expect(find.bySemanticsLabel(label), findsOneWidget);
      await ReadAloud.instance.setEnabled(false);
      await tester.pump();
      expect(find.bySemanticsLabel(label), findsNothing);
    });

    testWidgets('no button where there is no voice', (tester) async {
      final none = FakeNative(supported: false, name: 'test/none');
      addTearDown(none.dispose);
      ReadAloud.instance = none.reader();
      await pump(tester);
      expect(find.bySemanticsLabel(label), findsNothing);
    });

    testWidgets('tapping it reads the day, and the bar is up', (tester) async {
      await pump(tester);
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      final items =
          (native.last('speak').arguments['items'] as List).cast<String>();
      expect(items[0], 'Сабота, 14 ноември.');
      expect(items[1], '1 ноември по стар стил.');
      expect(
        items,
        contains(
          'Апостол: Втора посланица до Коринтјаните, глава 11, стихови 1 до 6.',
        ),
      );
      expect(find.bySemanticsLabel('Паузирај'), findsOneWidget);
    });

    testWidgets('choosing another day stops the reading', (tester) async {
      final vm = await pump(tester);
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Паузирај'), findsOneWidget);
      vm.selectDate(DateTime(2026, 11, 15));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.bySemanticsLabel('Паузирај'), findsNothing);
      expect(native.calls.where((c) => c.method == 'stop'), isNotEmpty);
    });
  });
}
