import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../models/bible.dart';
import '../theme/app_theme.dart';

/// One chapter set as running text: the book's name small over a large
/// chapter number, then the verses as a continuous serif paragraph per
/// section, each verse's number a small red superscript before it.
///
/// The text is plain `Text`, never selectable, and has no copy or share
/// action: that is a licensing requirement of the Macedonian Bible Association.
///
/// A reading that opens the chapter at [startVerse] has the view scroll there
/// once, and that verse is tinted. The verse's number carries a [GlobalKey];
/// the verses are one paragraph, so there is no row to scroll to.
///
/// While the chapter is read aloud, the verse at [readingIndex] is tinted and
/// kept in view, and a tapped verse is handed to [onVerseTap].
class BibleChapterView extends StatefulWidget {
  const BibleChapterView({
    super.key,
    required this.book,
    required this.chapter,
    required this.verses,
    required this.stories,
    required this.fontSize,
    this.startVerse,
    this.bottomPadding = 120,
    this.readingIndex,
    this.onVerseTap,
  });

  final Book book;
  final int chapter;
  final List<Verse> verses;
  final List<Story> stories;
  final double fontSize;
  final int? startVerse;

  /// Room under the last verse for the floating chapter bar.
  final double bottomPadding;

  /// The index in [verses] of the verse being read aloud.
  final int? readingIndex;

  /// A verse tapped while reading aloud, by its index in [verses]; null
  /// leaves the verses untappable.
  final ValueChanged<int>? onVerseTap;

  @override
  State<BibleChapterView> createState() => _BibleChapterViewState();
}

class _Section {
  _Section(this.titles, this.verses);
  final List<String> titles;
  final List<Verse> verses;
}

class _BibleChapterViewState extends State<BibleChapterView> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _startKey = GlobalKey();
  final GlobalKey _readingKey = GlobalKey();
  final Map<int, TapGestureRecognizer> _taps = {};

  /// The verse the view opens at: the first one numbered [startVerse] or
  /// above, so a reference to a verse the chapter lacks still lands near it.
  int? get _startNumber {
    final wanted = widget.startVerse;
    if (wanted == null) return null;
    for (final v in widget.verses) {
      if (v.verse >= wanted) return v.verse;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    if (_startNumber != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToStart());
    }
  }

  void _scrollToStart() {
    final target = _startKey.currentContext;
    if (!mounted || target == null) return;
    Scrollable.ensureVisible(target, alignment: 0.12, duration: Duration.zero);
  }

  @override
  void didUpdateWidget(covariant BibleChapterView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.readingIndex != null &&
        widget.readingIndex != oldWidget.readingIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _followReading());
    }
    if (widget.onVerseTap == null) _disposeTaps();
  }

  /// Keeps the verse being read in view: when its number has left the upper
  /// two thirds of the screen it is brought back to near the top.
  void _followReading() {
    final target = _readingKey.currentContext;
    if (!mounted || target == null || !_scroll.hasClients) return;
    final box = target.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;
    final position = _scroll.position;
    final top = viewport.getOffsetToReveal(box, 0).offset;
    final visibleFrom = position.pixels + position.viewportDimension * 0.05;
    final visibleTo = position.pixels + position.viewportDimension * 0.65;
    if (top >= visibleFrom && top <= visibleTo) return;
    final to = (top - position.viewportDimension * 0.15).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(to, duration: AppMotion.sheet, curve: AppMotion.ease);
    }
  }

  TapGestureRecognizer? _tapFor(int index) {
    final onTap = widget.onVerseTap;
    if (onTap == null) return null;
    return _taps.putIfAbsent(index, TapGestureRecognizer.new)
      ..onTap = () => widget.onVerseTap?.call(index);
  }

  void _disposeTaps() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _disposeTaps();
    _scroll.dispose();
    super.dispose();
  }

  List<_Section> _sections() {
    final stories = [...widget.stories]..sort((a, b) {
      final byVerse = a.verse.compareTo(b.verse);
      return byVerse != 0
          ? byVerse
          : a.orderIfSeveral.compareTo(b.orderIfSeveral);
    });
    final sections = <_Section>[];
    var next = 0;
    for (final verse in widget.verses) {
      final titles = <String>[];
      while (next < stories.length && stories[next].verse <= verse.verse) {
        titles.add(stories[next].title);
        next++;
      }
      if (sections.isEmpty || titles.isNotEmpty) {
        sections.add(_Section(titles, []));
      }
      sections.last.verses.add(verse);
    }
    return sections;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final startNumber = _startNumber;
    final reading = widget.readingIndex;
    final readingNumber =
        reading != null && reading >= 0 && reading < widget.verses.length
            ? widget.verses[reading].verse
            : null;
    final indexOf = {
      for (final (i, verse) in widget.verses.indexed) verse.verse: i,
    };
    final size = widget.fontSize;
    final bodyStyle = appTextStyle(
      family: fontSerif,
      size: size,
      height: 1.75,
      color: c.ink,
    );

    InlineSpan numberSpan(Verse verse) {
      return WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Padding(
          padding: const EdgeInsets.only(left: 2, right: 4),
          child: Transform.translate(
            offset: Offset(0, -size * 0.38),
            child: Text(
              '${verse.verse}',
              key:
                  verse.verse == readingNumber
                      ? _readingKey
                      : (verse.verse == startNumber ? _startKey : null),
              style: uiTextStyle(
                size * 0.55,
                weight: 700,
                color: c.primaryText,
                height: 1,
              ),
            ),
          ),
        ),
      );
    }

    Widget paragraph(_Section section) {
      return Text.rich(
        TextSpan(
          children: [
            for (final verse in section.verses) ...[
              numberSpan(verse),
              TextSpan(
                text: '${verse.text} ',
                recognizer: _tapFor(indexOf[verse.verse] ?? 0),
                style:
                    verse.verse == readingNumber ||
                            (readingNumber == null &&
                                verse.verse == startNumber)
                        ? TextStyle(backgroundColor: c.primaryTint)
                        : null,
              ),
            ],
          ],
        ),
        style: bodyStyle,
      );
    }

    final sections = _sections();
    return SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(26, 22, 26, widget.bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            label: '${widget.book.longName}, глава ${widget.chapter}',
            excludeSemantics: true,
            child: Column(
              children: [
                Text(
                  widget.book.longName.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: uiTextStyle(
                    AppType.small,
                    weight: 600,
                    letterSpacing: 1.4,
                    color: c.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.chapter}',
                  style: appTextStyle(
                    family: fontSerif,
                    size: 56,
                    weight: 700,
                    height: 1,
                    color: c.primaryText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final section in sections) ...[
            for (final title in section.titles)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 10),
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: uiTextStyle(
                      14,
                      weight: 600,
                      height: 1.35,
                      color: c.muted,
                    ),
                  ),
                ),
              ),
            paragraph(section),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
