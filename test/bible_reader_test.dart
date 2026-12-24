import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/models/bible.dart';
import 'package:pravoslaven/screens/bible_screen.dart';
import 'package:pravoslaven/screens/bible_reader.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/app_widgets.dart';
import 'package:pravoslaven/viewmodels/bible_viewmodel.dart';

/// The Bible tab is reader-first: it opens on a chapter, steps between
/// chapters across books, and chooses a chapter from a sheet. The database is
/// replaced by fakes, as in the other Bible tests.

const _gen = Book(
  bookNumber: 10,
  shortName: 'Бт',
  longName: 'Битие',
  bookColor: '',
  sortingOrder: 1,
);
const _exo = Book(
  bookNumber: 20,
  shortName: 'Из',
  longName: 'Излез',
  bookColor: '',
  sortingOrder: 2,
);
const _luke = Book(
  bookNumber: 490,
  shortName: 'Лк',
  longName: 'Лука',
  bookColor: '',
  sortingOrder: 3,
);

const _chaptersOf = {
  10: [1, 2, 3],
  20: [1, 2],
  490: [1, 2, 3, 4, 5, 6],
};

Future<(List<Verse>, List<Story>)> _loader(int book, int chapter) async => (
  [
    for (var v = 1; v <= 3; v++)
      Verse(
        bookNumber: book,
        chapter: chapter,
        verse: v,
        text: 'стих $v од $book:$chapter',
      ),
  ],
  [
    Story(
      bookNumber: book,
      chapter: chapter,
      verse: 2,
      orderIfSeveral: 0,
      title: 'Наслов $book:$chapter',
    ),
  ],
);

BibleViewModel _vm({
  (int, int)? last,
  List<(int, int)>? saved,
  List<Verse> hits = const [],
}) => BibleViewModel.forTesting(
  loadChapter: _loader,
  booksLoader: () async => [_gen, _exo, _luke],
  allChaptersLoader: () async => _chaptersOf,
  loadPosition: () async => last,
  savePosition: (b, c) async => saved?.add((b, c)),
  search: (_) async => hits,
  start: true,
);

Future<void> _pump(WidgetTester tester, BibleViewModel vm) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(darkTheme: false),
      home: Scaffold(body: BibleScreen(viewModel: vm)),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _inSheet(Finder f) =>
    find.descendant(of: find.byType(BottomSheet), matching: f);

void main() {
  testWidgets('a first launch opens Битие 1 as a chapter, not a book list', (
    tester,
  ) async {
    await _pump(tester, _vm());
    // The pill names the book and chapter; no heading, no list of books.
    expect(find.text('Битие 1'), findsOneWidget);
    expect(find.text('Свето Писмо'), findsNothing);
    expect(find.text('Стар завет'), findsNothing);
    expect(find.text('БИТИЕ'), findsOneWidget);
    // The chapter number, the section heading and the verses.
    expect(find.text('Наслов 10:1'), findsOneWidget);
    expect(
      find.textContaining('стих 3 од 10:1', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Глава 1 од 3'), findsOneWidget);
    expect(find.byType(BibleCopyrightNotice), findsOneWidget);
  });

  testWidgets('the verses flow as one paragraph per section', (tester) async {
    await _pump(tester, _vm());
    // Two sections (the heading is at verse 2): verse 1 alone, then 2 and 3.
    final paragraphs = tester.widgetList<RichText>(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('стих'),
      ),
    );
    expect(paragraphs.length, 2);
  });

  testWidgets('the last position is restored', (tester) async {
    await _pump(tester, _vm(last: (490, 3)));
    expect(find.text('Лука 3'), findsOneWidget);
    expect(find.text('Глава 3 од 6'), findsOneWidget);
  });

  testWidgets('a position that no longer exists falls back to the first', (
    tester,
  ) async {
    await _pump(tester, _vm(last: (999, 1)));
    expect(find.text('Битие 1'), findsOneWidget);
  });

  testWidgets('the position is saved as chapters are opened', (tester) async {
    final saved = <(int, int)>[];
    await _pump(tester, _vm(saved: saved));
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(saved.last, (10, 2));
  });

  testWidgets('next and previous cross a book boundary', (tester) async {
    await _pump(tester, _vm(last: (10, 3)));
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(find.text('Излез 1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('Битие 3'), findsOneWidget);
  });

  testWidgets(
    'there is no previous at the first chapter, no next at the last',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final vm = _vm();
      await _pump(tester, vm);
      expect(vm.hasPrevious, isFalse);
      expect(vm.hasNext, isTrue);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Претходна глава')),
        matchesSemantics(
          label: 'Претходна глава',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );

      await vm.openChapter(_luke, 6);
      await tester.pumpAndSettle();
      expect(vm.hasNext, isFalse);
      expect(vm.hasPrevious, isTrue);
      expect(find.text('Глава 6 од 6'), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets('a horizontal swipe on the text changes chapter', (tester) async {
    await _pump(tester, _vm());
    await tester.fling(
      find.byType(BibleChapterView),
      const Offset(-300, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.text('Битие 2'), findsOneWidget);
    await tester.fling(
      find.byType(BibleChapterView),
      const Offset(300, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.text('Битие 1'), findsOneWidget);
  });

  testWidgets('the picker opens a chosen book and chapter', (tester) async {
    await _pump(tester, _vm());
    await tester.tap(find.text('Битие 1'));
    await tester.pumpAndSettle();
    expect(_inSheet(find.text('Стар завет')), findsOneWidget);
    expect(_inSheet(find.text('Нов завет')), findsOneWidget);
    expect(_inSheet(find.text('Излез')), findsOneWidget);
    expect(_inSheet(find.text('2 глави')), findsOneWidget);
    // Only the full names: no abbreviation tile beside them.
    expect(_inSheet(find.text('Битие')), findsOneWidget);
    expect(_inSheet(find.text('Бт')), findsNothing);
    expect(_inSheet(find.text('Из')), findsNothing);
    // The New Testament is the other segment.
    expect(_inSheet(find.text('Лука')), findsNothing);

    await tester.tap(_inSheet(find.text('Излез')));
    await tester.pumpAndSettle();
    await tester.tap(_inSheet(find.text('2')));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Излез 2'), findsOneWidget);
  });

  testWidgets('the picker has the New Testament as its second segment', (
    tester,
  ) async {
    await _pump(tester, _vm());
    await tester.tap(find.text('Битие 1'));
    await tester.pumpAndSettle();
    await tester.tap(_inSheet(find.text('Нов завет')));
    await tester.pumpAndSettle();
    expect(_inSheet(find.text('Лука')), findsOneWidget);
    expect(_inSheet(find.text('Излез')), findsNothing);
  });

  testWidgets('the chapter pill opens the chapter grid of the open book', (
    tester,
  ) async {
    await _pump(tester, _vm());
    await tester.tap(find.text('Глава 1 од 3'));
    await tester.pumpAndSettle();
    expect(_inSheet(find.text('ГЛАВА')), findsOneWidget);
    await tester.tap(_inSheet(find.text('3')));
    await tester.pumpAndSettle();
    expect(find.text('Битие 3'), findsOneWidget);
  });

  testWidgets('the text size is chosen in a sheet and kept in the view model', (
    tester,
  ) async {
    final vm = _vm();
    await _pump(tester, vm);
    expect(vm.fontSize, 20);
    await tester.tap(find.text('Аа'));
    await tester.pumpAndSettle();
    expect(_inSheet(find.text('Големина на текстот')), findsOneWidget);
    await tester.tap(_inSheet(find.byIcon(Icons.add)));
    await tester.pumpAndSettle();
    expect(vm.fontSize, 22);
  });

  testWidgets('the notice stays on the reader, the picker and the search', (
    tester,
  ) async {
    final hit = [
      const Verse(bookNumber: 20, chapter: 2, verse: 2, text: 'стих 2 од 20:2'),
    ];
    final vm = _vm(hits: hit);
    await _pump(tester, vm);
    expect(find.byType(BibleCopyrightNotice), findsOneWidget);

    await tester.tap(find.text('Битие 1'));
    await tester.pumpAndSettle();
    expect(find.byType(BibleCopyrightNotice), findsOneWidget);
    await tester.tapAt(const Offset(5, 5)); // the barrier
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    // The tab's own, and the one the search carries.
    expect(find.byType(BibleCopyrightNotice), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'стих');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Излез 2:2'), findsOneWidget);
    expect(find.byType(BibleCopyrightNotice), findsNWidgets(2));

    // A result opens its chapter at its verse.
    await tester.tap(find.text('Излез 2:2'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Излез 2'), findsOneWidget);
    expect(vm.startVerse, 2);
  });

  testWidgets('no text on the Bible screen can be selected or copied', (
    tester,
  ) async {
    await _pump(tester, _vm());
    void none() {
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byType(SelectionArea), findsNothing);
      expect(find.byType(SelectableRegion), findsNothing);
      expect(find.byType(EditableText), findsNothing);
    }

    none();
    await tester.tap(find.text('Битие 1'));
    await tester.pumpAndSettle();
    none();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    // The search field is the one editable thing, and it holds the query.
    expect(find.byType(SelectableText), findsNothing);
    expect(find.byType(SelectionArea), findsNothing);
  });

  testWidgets('a reference opens the chapter at its first verse, marked', (
    tester,
  ) async {
    final vm = _vm();
    await _pump(tester, vm);
    await vm.selectBookByReference('Лука 6:2-3');
    await tester.pumpAndSettle();
    expect(find.text('Лука 6'), findsOneWidget);
    expect(vm.startVerse, 2);

    final paragraph = tester
        .widgetList<RichText>(find.byType(RichText))
        .firstWhere((w) => w.text.toPlainText().contains('стих 2 од'));
    var marked = false;
    paragraph.text.visitChildren((span) {
      if (span is TextSpan &&
          (span.text ?? '').startsWith('стих 2 ') &&
          span.style?.backgroundColor != null) {
        marked = true;
      }
      return true;
    });
    expect(marked, isTrue);
  });

  testWidgets('a failing database says so quietly and can be retried', (
    tester,
  ) async {
    final onError = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = onError);
    var calls = 0;
    final vm = BibleViewModel.forTesting(
      loadChapter: _loader,
      booksLoader: () async {
        if (calls++ == 0) throw StateError('no database');
        return [_gen, _exo, _luke];
      },
      allChaptersLoader: () async => _chaptersOf,
      start: true,
    );
    await _pump(tester, vm);
    expect(find.text('Светото Писмо не може да се отвори.'), findsOneWidget);
    expect(find.byType(BibleCopyrightNotice), findsOneWidget);

    await tester.tap(find.text('Обиди се повторно'));
    await tester.pumpAndSettle();
    expect(find.text('Битие 1'), findsOneWidget);
  });

  testWidgets('the floating bar hugs its text and stays inside the screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, _vm());
    final pill = tester.getRect(find.text('Глава 1 од 3'));
    final previous = tester.getRect(find.bySemanticsLabel('Претходна глава'));
    final next = tester.getRect(find.bySemanticsLabel('Следна глава'));
    for (final r in [previous, pill, next]) {
      expect(r.left, greaterThanOrEqualTo(20));
      expect(r.right, lessThanOrEqualTo(390 - 20));
    }
    // The pill is its text with 22 px on each side, not the width of the row.
    // (The test font is wide, so the pill is held to the room between the
    // circles rather than to half the width.)
    final pillBox = tester.getRect(
      find
          .ancestor(
            of: find.text('Глава 1 од 3'),
            matching: find.byType(Pressable),
          )
          .first,
    );
    expect(pillBox.width, closeTo(pill.width + 44, 0.5));
    expect(pillBox.width, lessThan(390 - 2 * 20 - 2 * (48 + 10)));
    // Centred as a group, 10 px between the controls.
    expect(next.left - pillBox.right, closeTo(10, 0.5));
    expect(pillBox.left - previous.right, closeTo(10, 0.5));
    expect((previous.left + next.right) / 2, closeTo(195, 0.5));
  });

  testWidgets('the text can be scrolled clear of the floating bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, _vm());
    final scroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).first,
    );
    final area = tester.getRect(find.byType(SingleChildScrollView).first);
    final bar = tester.getRect(find.bySemanticsLabel('Претходна глава'));
    final padding = (scroll.padding as EdgeInsets).bottom;
    expect(padding, greaterThanOrEqualTo(area.bottom - bar.top));
  });
}
