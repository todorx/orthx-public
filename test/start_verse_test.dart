import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/models/bible.dart';
import 'package:pravoslaven/screens/bible_reader.dart';
import 'package:pravoslaven/screens/bible_screen.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/viewmodels/bible_viewmodel.dart';

const _luke = Book(
  bookNumber: 490,
  shortName: 'Лк',
  longName: 'Лука',
  bookColor: '',
  sortingOrder: 42,
);

Future<(List<Verse>, List<Story>)> _chapter(int book, int chapter) async => (
  [
    for (var v = 1; v <= 49; v++)
      Verse(
        bookNumber: book,
        chapter: chapter,
        verse: v,
        text: 'стих $v ${'слово ' * 14}',
      ),
  ],
  const <Story>[],
);

/// A chapter opened from a reading that starts at [startVerse]. The reading's
/// way in goes through the Bible database, so the verse is set here instead.
class _OpenedAt extends BibleViewModel {
  _OpenedAt(this._at)
    : super.forTesting(loadChapter: _chapter, book: _luke, chapters: [6]);

  final int? _at;

  @override
  int? get startVerse => _at;
}

Future<void> _open(WidgetTester tester, int? startVerse) async {
  final vm = _OpenedAt(startVerse);
  await vm.selectChapter(6);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(darkTheme: false),
      home: Scaffold(body: BibleScreen(viewModel: vm)),
    ),
  );
}

/// Where the chapter's text is scrolled to, and the number of the verse the
/// view opens at (the verses are one paragraph, so the verse is found by its
/// number, which carries the key the view scrolls to).
double _scrolled(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

Finder _number(int v) => find.text('$v');

void main() {
  test('a reference gives its book, chapter and first verse', () {
    expect(BibleViewModel.parseReference('Лука 6:31-36'), ('Лука', 6, 31));
    expect(BibleViewModel.parseReference('1 Коринтјаните 4:9-16'), (
      '1 Коринтјаните',
      4,
      9,
    ));
    expect(BibleViewModel.parseReference('Матеј 10:32-33, 37-38; 19:27-30'), (
      'Матеј',
      10,
      32,
    ));
    expect(BibleViewModel.parseReference('John 3.16'), ('John', 3, 16));
    expect(BibleViewModel.parseReference('Псалми 50'), ('Псалми', 50, null));
  });

  testWidgets('a reading opens the chapter at its first verse', (tester) async {
    await _open(tester, 31);
    // The view has scrolled down to the verse, which is near its top ...
    expect(_scrolled(tester), greaterThan(0));
    final view = tester.getTopLeft(find.byType(BibleChapterView)).dy;
    final at = tester.getTopLeft(_number(31)).dy - view;
    expect(at, greaterThan(0));
    expect(at, lessThan(120));

    // ... and the verses before it are still there above.
    await tester.drag(find.byType(Scrollable), const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(_scrolled(tester), 0);
    expect(tester.getTopLeft(_number(1)).dy, greaterThan(view));
  });

  testWidgets('a chapter opened any other way starts at the top', (
    tester,
  ) async {
    await _open(tester, null);
    expect(_scrolled(tester), 0);
    expect(_number(1), findsWidgets);
  });
}
