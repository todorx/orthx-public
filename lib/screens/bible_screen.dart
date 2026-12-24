import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../theme/read_aloud_controls.dart';
import '../viewmodels/bible_viewmodel.dart';
import 'bible_notice.dart';
import 'bible_picker.dart';
import '../theme/skeleton.dart';
import 'bible_reader.dart';
import 'bible_search.dart';

export 'bible_notice.dart' show BibleCopyrightNotice, kBibleCopyrightNotice;

/// The Библија tab: it opens on a chapter, the one last read, and is read
/// from there. The book and chapter are chosen in a sheet from the pill at the
/// top; the floating bar at the bottom steps between chapters.
///
/// Licensing, all of it required by the Macedonian Bible Association: the
/// copyright notice is pinned under the text at all times, the text cannot be
/// selected and has no copy or share action, and capture protection is held by
/// the shell for as long as this tab is shown. The picker and the search are
/// sheets over the tab (not pushed pages), so that protection never lapses
/// while Bible text is on screen.
class BibleScreen extends StatelessWidget {
  const BibleScreen({super.key, required this.viewModel});

  final BibleViewModel viewModel;

  Future<void> _openPicker(
    BuildContext context, {
    bool chapters = false,
  }) async {
    final pick = await showBiblePicker(
      context,
      viewModel,
      chapterGrid: chapters,
    );
    if (pick != null) await viewModel.openChapter(pick.$1, pick.$2);
  }

  Future<void> _openSearch(BuildContext context) async {
    final hit = await showBibleSearch(context, viewModel);
    if (hit == null) return;
    final book = viewModel.books.where((b) => b.bookNumber == hit.bookNumber);
    if (book.isEmpty) return;
    await viewModel.openChapter(book.first, hit.chapter, startVerse: hit.verse);
  }

  void _onSwipe(DragEndDetails details) {
    final dx = details.primaryVelocity ?? 0;
    if (dx < -250 && viewModel.hasNext) {
      viewModel.nextChapter();
    } else if (dx > 250 && viewModel.hasPrevious) {
      viewModel.previousChapter();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final vm = viewModel;
        final book = vm.selectedBook;
        final chapter = vm.selectedChapter;
        final ready =
            book != null &&
            chapter != null &&
            !vm.isLoadingChapter &&
            !vm.failed;

        final Widget body;
        if (vm.failed) {
          body = _QuietMessage(
            icon: Icons.menu_book_outlined,
            text: 'Светото Писмо не може да се отвори.',
            actionLabel: 'Обиди се повторно',
            onAction: vm.retry,
          );
        } else if (!ready) {
          body = const _QuietMessage(
            busy: true,
            text: 'Се подготвува Светото Писмо…',
          );
        } else {
          body = Column(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragEnd: _onSwipe,
                  child: BibleChapterView(
                    key: ValueKey('${book.bookNumber}:$chapter'),
                    book: book,
                    chapter: chapter,
                    verses: vm.verses,
                    stories: vm.stories,
                    fontSize: vm.fontSize,
                    startVerse: vm.startVerse,
                    readingIndex: vm.readingIndex,
                    onVerseTap: vm.isReading ? vm.readFromVerse : null,
                  ),
                ),
              ),
              // While the chapter is read aloud its bar takes the place of
              // the chapter bar: changing chapter by hand would stop it.
              if (vm.isReading)
                ReadAloudBar(owner: vm)
              else
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.colors.page,
                    border: Border(top: BorderSide(color: context.colors.line)),
                  ),
                  padding: const EdgeInsets.fromLTRB(
                    kPageMargin,
                    AppSpace.s,
                    kPageMargin,
                    AppSpace.m,
                  ),
                  child: _FloatingBar(
                    label: 'Глава $chapter од ${vm.chapters.length}',
                    onPrevious: vm.hasPrevious ? vm.previousChapter : null,
                    onNext: vm.hasNext ? vm.nextChapter : null,
                    onChapters: () => _openPicker(context, chapters: true),
                  ),
                ),
            ],
          );
        }

        return Column(
          children: [
            _TopBar(
              label:
                  book == null || chapter == null
                      ? 'Библија'
                      : '${book.longName} $chapter',
              onPick: vm.books.isEmpty ? null : () => _openPicker(context),
              onTextSize: () => _showTextSize(context),
              onSearch: vm.books.isEmpty ? null : () => _openSearch(context),
              listen:
                  ready
                      ? ListenButton(
                        owner: vm,
                        label: 'Слушај ја главата на глас',
                        style: ListenButtonStyle.plain,
                        onListen: vm.startReading,
                      )
                      : null,
            ),
            Expanded(child: body),
            const BibleCopyrightNotice(),
          ],
        );
      },
    );
  }

  void _showTextSize(BuildContext context) {
    showAppSheet<void>(
      context: context,
      builder:
          (sheetContext) => ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) {
              final c = context.colors;
              final vm = viewModel;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Големина на текстот',
                      style: headingTextStyle(AppType.title, color: c.ink),
                    ),
                  ),
                  const SizedBox(height: AppSpace.l),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleIconButton(
                        icon: Icons.remove,
                        label: 'Помали букви',
                        onTap:
                            vm.fontSize > BibleViewModel.minFontSize
                                ? vm.decreaseFontSize
                                : null,
                      ),
                      SizedBox(
                        width: 88,
                        child: Text(
                          '${vm.fontSize.round()}',
                          textAlign: TextAlign.center,
                          style: uiTextStyle(
                            AppType.title,
                            weight: 700,
                            color: c.ink,
                          ),
                        ),
                      ),
                      CircleIconButton(
                        icon: Icons.add,
                        label: 'Поголеми букви',
                        onTap:
                            vm.fontSize < BibleViewModel.maxFontSize
                                ? vm.increaseFontSize
                                : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.l),
                  AppCard(
                    child: Text(
                      'Така изгледа текстот при оваа големина.',
                      style: appTextStyle(
                        family: fontSerif,
                        size: vm.fontSize,
                        height: 1.75,
                        color: c.ink,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

/// The reader's top bar: the book and chapter as a pill that opens the
/// picker, the listen button, "Аа" for the text size and the search. A
/// hairline closes it.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.label,
    required this.onPick,
    required this.onTextSize,
    required this.onSearch,
    this.listen,
  });

  final String label;
  final VoidCallback? onPick;
  final VoidCallback onTextSize;
  final VoidCallback? onSearch;

  /// The listen button, which hides itself where there is no voice.
  final Widget? listen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.fromLTRB(
        kPageMargin,
        MediaQuery.paddingOf(context).top + AppSpace.s,
        AppSpace.s,
        AppSpace.m,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                enabled: onPick != null,
                label: 'Избери книга и глава, сега $label',
                excludeSemantics: true,
                onTap: onPick,
                child: Pressable(
                  onTap: onPick,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: AppSize.touch),
                    padding: const EdgeInsets.only(left: 16, right: 12),
                    decoration: BoxDecoration(
                      color: c.chip,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: uiTextStyle(
                              AppType.body,
                              weight: 700,
                              color: c.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.keyboard_arrow_down, size: 20, color: c.ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s),
          if (listen != null) listen!,
          _BarButton(
            label: 'Големина на текстот',
            onTap: onTextSize,
            child: Text(
              'Аа',
              style: appTextStyle(
                family: fontSerif,
                size: 18,
                weight: 700,
                color: c.ink,
              ),
            ),
          ),
          _BarButton(
            label: 'Пребарај во Библијата',
            onTap: onSearch,
            child: Icon(Icons.search, size: 22, color: c.ink),
          ),
        ],
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        scale: 0.92,
        child: SizedBox(width: 48, height: 48, child: Center(child: child)),
      ),
    );
  }
}

/// The one thing on the screen with a soft shadow: previous chapter, the
/// "Глава N од M" pill, next chapter. A button with nothing to go to is dimmed
/// and does nothing.
class _FloatingBar extends StatelessWidget {
  const _FloatingBar({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    required this.onChapters,
  });

  final String label;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onChapters;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // The bar floats over the verses, so it is a control, not reading text:
    // past this it would grow over most of the page, and its label, ellipsized
    // to "Глава 2…", would say nothing.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kPageMargin),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _FloatingCircle(
              icon: Icons.chevron_left,
              label: 'Претходна глава',
              onTap: onPrevious,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Semantics(
                button: true,
                label: label,
                hint: 'Избери глава',
                excludeSemantics: true,
                onTap: onChapters,
                child: Pressable(
                  onTap: onChapters,
                  child: Container(
                    // As wide as its text: a Container with an alignment would
                    // fill the row and push the circles to the screen edges.
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: [
                        BoxShadow(
                          color: c.primary.withValues(alpha: 0.3),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: uiTextStyle(
                          AppType.body,
                          weight: 700,
                          color: c.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _FloatingCircle(
              icon: Icons.chevron_right,
              label: 'Следна глава',
              onTap: onNext,
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingCircle extends StatelessWidget {
  const _FloatingCircle({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        scale: 0.92,
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.surface,
              border: Border.all(color: c.line),
              boxShadow: [
                BoxShadow(
                  color: c.ink.withValues(alpha: 0.12),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, size: 22, color: c.ink),
          ),
        ),
      ),
    );
  }
}

/// Loading and failure, said quietly in the middle of the page. The database
/// is unscrambled the first time it is used, which takes a moment.
class _QuietMessage extends StatelessWidget {
  const _QuietMessage({
    required this.text,
    this.icon,
    this.busy = false,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final IconData? icon;
  final bool busy;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (busy) {
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(kPageMargin),
        child: SkeletonList(semanticLabel: text, count: 5),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(kPageMargin),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: 36, color: c.muted),
            const SizedBox(height: AppSpace.m),
            Text(
              text,
              textAlign: TextAlign.center,
              style: uiTextStyle(AppType.body, height: 1.4, color: c.muted),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpace.l),
              PillButton(
                label: actionLabel!,
                onPressed: onAction,
                tone: PillTone.secondary,
                expand: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
