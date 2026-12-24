import 'package:flutter/material.dart';

import '../models/bible.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../viewmodels/bible_viewmodel.dart';

/// The first book of the New Testament in the database's numbering; the
/// books before it are the Old Testament.
const int kFirstNewTestamentBook = 470;

/// A book and a chapter of it, as the picker hands them back.
typedef BiblePick = (Book book, int chapter);

/// Opens the book and chapter picker as a tall sheet and resolves with the
/// choice, or null when it is dismissed. With [chapterGrid] it opens on the
/// open book's chapters rather than on the list of books.
Future<BiblePick?> showBiblePicker(
  BuildContext context,
  BibleViewModel vm, {
  bool chapterGrid = false,
}) {
  return showAppSheet<BiblePick>(
    context: context,
    builder:
        (sheetContext) => ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
          ),
          child: _BiblePicker(
            vm: vm,
            startOnChapters: chapterGrid,
            onPick:
                (book, chapter) =>
                    Navigator.of(sheetContext).pop<BiblePick>((book, chapter)),
          ),
        ),
  );
}

class _BiblePicker extends StatefulWidget {
  const _BiblePicker({
    required this.vm,
    required this.startOnChapters,
    required this.onPick,
  });

  final BibleViewModel vm;
  final bool startOnChapters;
  final void Function(Book book, int chapter) onPick;

  @override
  State<_BiblePicker> createState() => _BiblePickerState();
}

class _BiblePickerState extends State<_BiblePicker> {
  late bool _newTestament =
      (widget.vm.selectedBook?.bookNumber ?? 0) >= kFirstNewTestamentBook;
  late Book? _chosen = widget.startOnChapters ? widget.vm.selectedBook : null;

  @override
  Widget build(BuildContext context) {
    final chosen = _chosen;
    if (chosen != null) {
      return _ChapterGrid(
        book: chosen,
        chapters: widget.vm.chaptersOf(chosen),
        current:
            chosen.bookNumber == widget.vm.selectedBook?.bookNumber
                ? widget.vm.selectedChapter
                : null,
        onBack: () => setState(() => _chosen = null),
        onPick: (chapter) => widget.onPick(chosen, chapter),
      );
    }
    final books =
        widget.vm.books
            .where(
              (b) => (b.bookNumber >= kFirstNewTestamentBook) == _newTestament,
            )
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Segmented(
          labels: const ['Стар завет', 'Нов завет'],
          selected: _newTestament ? 1 : 0,
          onChanged: (i) => setState(() => _newTestament = i == 1),
        ),
        const SizedBox(height: AppSpace.l),
        _BookGrid(
          books: books,
          chapterCount: (b) => widget.vm.chaptersOf(b).length,
          onTap: (book) => setState(() => _chosen = book),
        ),
      ],
    );
  }
}

/// Two choices in one pill: the chosen one is raised onto a white surface.
class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.chip,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                label: labels[i],
                excludeSemantics: true,
                onTap: () => onChanged(i),
                child: Pressable(
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: AppMotion.of(context, AppMotion.press),
                    curve: AppMotion.ease,
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? c.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: i == selected ? c.line : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      labels[i],
                      style: uiTextStyle(
                        AppType.body,
                        weight: 700,
                        color: i == selected ? c.ink : c.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The books as cards of two, or of one at large text sizes: a card with the
/// full name and the number of chapters. A card grows with its text.
class _BookGrid extends StatelessWidget {
  const _BookGrid({
    required this.books,
    required this.chapterCount,
    required this.onTap,
  });

  final List<Book> books;
  final int Function(Book) chapterCount;
  final ValueChanged<Book> onTap;

  @override
  Widget build(BuildContext context) {
    final columns = MediaQuery.textScalerOf(context).scale(15) > 21 ? 1 : 2;
    final rows = <Widget>[];
    for (var i = 0; i < books.length; i += columns) {
      final cells = <Widget>[];
      for (var j = 0; j < columns; j++) {
        if (j > 0) cells.add(const SizedBox(width: AppSpace.s));
        cells.add(
          Expanded(
            child:
                i + j < books.length
                    ? _BookCard(
                      book: books[i + j],
                      count: chapterCount(books[i + j]),
                      onTap: () => onTap(books[i + j]),
                    )
                    : const SizedBox.shrink(),
          ),
        );
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpace.s));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cells,
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

String _chaptersLabel(int n) => n == 1 ? '1 глава' : '$n глави';

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.count,
    required this.onTap,
  });

  final Book book;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      radius: AppRadius.row,
      padding: const EdgeInsets.all(AppSpace.m),
      semanticLabel:
          count > 0
              ? '${book.longName}, ${_chaptersLabel(count)}'
              : book.longName,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  book.longName,
                  style: uiTextStyle(
                    AppType.body,
                    weight: 600,
                    height: 1.25,
                    color: c.ink,
                  ),
                ),
                if (count > 0)
                  Text(
                    _chaptersLabel(count),
                    style: uiTextStyle(AppType.caption, color: c.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterGrid extends StatelessWidget {
  const _ChapterGrid({
    required this.book,
    required this.chapters,
    required this.current,
    required this.onBack,
    required this.onPick,
  });

  final Book book;
  final List<int> chapters;
  final int? current;
  final VoidCallback onBack;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CircleIconButton(
              icon: Icons.chevron_left,
              label: 'Назад кон книгите',
              onTap: onBack,
            ),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  book.longName,
                  style: headingTextStyle(AppType.title, color: c.ink),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.l),
        const SectionLabel('ГЛАВА'),
        const SizedBox(height: AppSpace.m),
        Wrap(
          spacing: AppSpace.s,
          runSpacing: AppSpace.s,
          children: [
            for (final chapter in chapters)
              _ChapterTile(
                chapter: chapter,
                selected: chapter == current,
                onTap: () => onPick(chapter),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({
    required this.chapter,
    required this.selected,
    required this.onTap,
  });

  final int chapter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Глава $chapter',
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.primary : c.surface,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: selected ? c.primary : c.line),
          ),
          child: Text(
            '$chapter',
            style: uiTextStyle(
              AppType.body,
              weight: 700,
              color: selected ? c.onPrimary : c.ink,
            ),
          ),
        ),
      ),
    );
  }
}
