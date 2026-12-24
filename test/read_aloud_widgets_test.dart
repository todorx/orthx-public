import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/data/prayers_data.dart';
import 'package:pravoslaven/models/bible.dart';
import 'package:pravoslaven/screens/accessibility.dart';
import 'package:pravoslaven/screens/bible_screen.dart';
import 'package:pravoslaven/screens/prayers_screen.dart';
import 'package:pravoslaven/services/read_aloud.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/read_aloud_controls.dart';
import 'package:pravoslaven/viewmodels/bible_viewmodel.dart';
import 'package:pravoslaven/viewmodels/pravoslaven_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'read_aloud_fake.dart';

/// A view model whose favourites live in memory, not in the database.
class _Vm extends PravoslavenViewModel {
  _Vm() : super(loadDay: (y, m, d) async => null);

  @override
  Set<String> get favoritePrayerIds => const {};

  @override
  Future<void> toggleFavoritePrayer(String id) async {}
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await ReadAloud.instance.ensureReady();
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(darkTheme: false),
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
}

/// The listen button and the bar of one page, as a screen puts them.
class _Page extends StatelessWidget {
  const _Page({required this.reader});

  final ReadAloud reader;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Align(
        alignment: Alignment.topRight,
        child: ListenButton(
          owner: 'page',
          reader: reader,
          onListen: () => reader.speak('page', ['Прво.', 'Второ.', 'Трето.']),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 16,
        child: ReadAloudBar(owner: 'page', reader: reader),
      ),
    ],
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('mk'));

  late FakeNative native;
  late ReadAloud reader;

  // The reader is made ready inside each test (in _pump), in the test's own
  // zone: a future completed in setUp's zone is not awaited reliably there.
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    native = FakeNative();
    reader = native.reader();
    ReadAloud.instance = reader;
  });

  tearDown(() {
    native.dispose();
    ReadAloud.instance = null;
  });

  group('ListenButton and ReadAloudBar', () {
    testWidgets('nothing shows where there is no voice', (tester) async {
      final android = FakeNative(supported: false, name: 'test/none');
      addTearDown(android.dispose);
      final none = android.reader();
      ReadAloud.instance = none;
      await _pump(tester, _Page(reader: none));
      expect(find.bySemanticsLabel('Слушај на глас'), findsNothing);
      expect(find.bySemanticsLabel('Паузирај'), findsNothing);
    });

    testWidgets('nothing shows when turned off in Пристапност', (tester) async {
      await _pump(tester, _Page(reader: reader));
      expect(find.bySemanticsLabel('Слушај на глас'), findsOneWidget);
      await reader.setEnabled(false);
      await tester.pump();
      expect(find.bySemanticsLabel('Слушај на глас'), findsNothing);
    });

    testWidgets('listen starts the reading and shows the bar', (tester) async {
      await _pump(tester, _Page(reader: reader));
      expect(find.bySemanticsLabel('Паузирај'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Слушај на глас'));
      await tester.pumpAndSettle();
      expect(native.last('speak').arguments['items'], [
        'Прво.',
        'Второ.',
        'Трето.',
      ]);
      // The listen button now stops, and the bar is up.
      expect(
        find.bySemanticsLabel('Запри го читањето на глас'),
        findsOneWidget,
      );
      for (final label in [
        'Претходно',
        'Паузирај',
        'Следно',
        'Запри го читањето',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      expect(
        find.bySemanticsLabel('Брзина на читање: Нормално'),
        findsOneWidget,
      );
      expect(find.text('1×'), findsOneWidget);
    });

    testWidgets('the bar pauses, resumes, skips, changes speed and stops', (
      tester,
    ) async {
      await _pump(tester, _Page(reader: reader));
      await tester.tap(find.bySemanticsLabel('Слушај на глас'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Паузирај'));
      await tester.pump();
      expect(native.last('pause').method, 'pause');
      expect(find.bySemanticsLabel('Продолжи'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Продолжи'));
      await tester.pump();
      expect(native.last('resume').method, 'resume');

      await tester.tap(find.bySemanticsLabel('Следно'));
      await tester.pump();
      expect(native.last('speak').arguments['startIndex'], 1);

      await tester.tap(find.bySemanticsLabel('Претходно'));
      await tester.pump();
      expect(native.last('speak').arguments['startIndex'], 0);

      await tester.tap(find.bySemanticsLabel('Брзина на читање: Нормално'));
      await tester.pump();
      expect(reader.rate, 1.25);
      expect(find.text('1,25×'), findsOneWidget);
      expect(native.last('setRate').arguments, {'rate': 1.25});

      await tester.tap(find.bySemanticsLabel('Запри го читањето'));
      await tester.pumpAndSettle();
      expect(native.last('stop').method, 'stop');
      expect(find.bySemanticsLabel('Паузирај'), findsNothing);
      expect(find.bySemanticsLabel('Слушај на глас'), findsOneWidget);
    });

    testWidgets('a pause from the phone shows on the bar', (tester) async {
      await _pump(tester, _Page(reader: reader));
      await tester.tap(find.bySemanticsLabel('Слушај на глас'));
      await tester.pumpAndSettle();
      await native.event('paused');
      await tester.pump();
      expect(find.bySemanticsLabel('Продолжи'), findsOneWidget);
    });

    testWidgets('the bar goes when the text is read to the end', (
      tester,
    ) async {
      await _pump(tester, _Page(reader: reader));
      await tester.tap(find.bySemanticsLabel('Слушај на глас'));
      await tester.pumpAndSettle();
      await native.event('finished');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Паузирај'), findsNothing);
    });

    testWidgets('another page\'s reading shows no bar here', (tester) async {
      await _pump(tester, _Page(reader: reader));
      await reader.speak('other page', ['Амин.']);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Паузирај'), findsNothing);
      expect(find.bySemanticsLabel('Слушај на глас'), findsOneWidget);
    });

    testWidgets('every control is at least 48 by 48', (tester) async {
      await _pump(tester, _Page(reader: reader));
      await tester.tap(find.bySemanticsLabel('Слушај на глас'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
  });

  // Needs the real Lord's Prayer, which the public source replaces with a
  // placeholder (docs/OPEN_SOURCE.md).
  testWidgets(
    'a prayer is read from its page and stops when it closes',
    skip:
        !PrayersData.prayersList.any(
          (p) => p.title == 'Оче наш (Молитва Господова)',
        ),
    (tester) async {
      ReadAloud.instance = reader;
      final vm = _Vm();
      await _pump(
        tester,
        PrayersScreen(viewModel: vm, now: () => DateTime(2026, 11, 13, 13)),
      );
      await tester.tap(find.text('Оче наш (Молитва Господова)'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Слушај ја молитвата на глас'));
      await tester.pumpAndSettle();
      final items = native.last('speak').arguments['items'] as List;
      expect(items.first, 'Оче наш Молитва Господова.');
      expect(items.last, 'Амин.');
      expect(find.bySemanticsLabel('Паузирај'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Назад кон молитвите'));
      await tester.pumpAndSettle();
      expect(native.last('stop').method, 'stop');
      expect(reader.state, ReadAloudState.idle);
    },
  );

  testWidgets('the Bible reads the chapter, tints the verse, and a tapped '
      'verse is read from', (tester) async {
    const book = Book(
      bookNumber: 470,
      shortName: 'Мт',
      longName: 'Матеј',
      bookColor: '',
      sortingOrder: 40,
    );
    final vm = BibleViewModel.forTesting(
      loadChapter:
          (b, c) async => (
            [
              for (var v = 1; v <= 3; v++)
                Verse(bookNumber: b, chapter: c, verse: v, text: 'Стих $v.'),
            ],
            const <Story>[],
          ),
      book: book,
      chapters: const [1, 2],
      reader: reader,
    );
    await vm.openChapter(book, 1);
    ReadAloud.instance = reader;
    await _pump(tester, BibleScreen(viewModel: vm));

    // The chapter bar until the chapter is read.
    expect(find.bySemanticsLabel('Следна глава'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Слушај ја главата на глас'));
    await tester.pumpAndSettle();
    expect(native.last('speak').arguments['items'], [
      'Матеј, глава 1. Стих 1.',
      'Стих 2.',
      'Стих 3.',
    ]);
    expect(find.bySemanticsLabel('Следна глава'), findsNothing);
    expect(find.bySemanticsLabel('Паузирај'), findsOneWidget);
    // The copyright notice stays under the text.
    expect(find.byType(BibleCopyrightNotice), findsOneWidget);

    await native.event('itemStarted', index: 1);
    await tester.pumpAndSettle();
    expect(vm.readingIndex, 1);
    final tinted = _tintedVerses(tester);
    expect(tinted, ['Стих 2. ']);

    await tester.tapOnText(find.textRange.ofSubstring('Стих 3.'));
    await tester.pump();
    expect(native.last('speak').arguments['startIndex'], 2);

    await tester.tap(find.bySemanticsLabel('Запри го читањето'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Следна глава'), findsOneWidget);
    expect(_tintedVerses(tester), isEmpty);
  });

  testWidgets('Пристапност has the read-aloud switch and speed', (
    tester,
  ) async {
    ReadAloud.instance = reader;
    await _pump(
      tester,
      Builder(
        builder:
            (context) => TextButton(
              onPressed: () => showAccessibilitySheet(context),
              child: const Text('open'),
            ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Читање на глас'), findsOneWidget);
    expect(find.bySemanticsLabel('Брзина на читање: Брзо'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Брзина на читање: Брзо'));
    await tester.pump();
    expect(reader.rate, 1.5);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('read_aloud_rate'), 1.5);

    await tester.tap(find.textContaining('Копче „Слушај“'));
    await tester.pumpAndSettle();
    expect(reader.enabled.value, isFalse);
    expect(prefs.getBool('read_aloud_enabled'), isFalse);
    // The speed goes with the switch.
    expect(find.bySemanticsLabel('Брзина на читање: Брзо'), findsNothing);
  });

  testWidgets('Пристапност has no read-aloud section without a voice', (
    tester,
  ) async {
    final android = FakeNative(supported: false, name: 'test/none');
    addTearDown(android.dispose);
    ReadAloud.instance = android.reader();
    await _pump(
      tester,
      Builder(
        builder:
            (context) => TextButton(
              onPressed: () => showAccessibilitySheet(context),
              child: const Text('open'),
            ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Читање на глас'), findsNothing);
  });
}

/// The texts of the verses drawn with a tint behind them.
List<String> _tintedVerses(WidgetTester tester) {
  final out = <String>[];
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    rich.text.visitChildren((span) {
      if (span is TextSpan &&
          span.text != null &&
          span.style?.backgroundColor != null) {
        out.add(span.text!);
      }
      return true;
    });
  }
  return out;
}
