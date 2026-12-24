import 'package:flutter/material.dart';

import 'word_fit_text.dart';

/// A title that flies from a list row to the heading of the page it opens:
/// the same [tag] on both, and in flight the text style is blended from one
/// to the other, so the words do not jump when the sizes differ.
///
/// With reduced motion (`MediaQuery.disableAnimationsOf`) it is plain text, no
/// hero.
class TitleHero extends StatelessWidget {
  const TitleHero({
    super.key,
    required this.tag,
    required this.text,
    required this.style,
  });

  final Object tag;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return WordFitText(text, style: style);
    }
    return Hero(
      tag: tag,
      flightShuttleBuilder: _shuttle,
      // A Hero is lifted out of its page into the overlay, where there is no
      // Material to give its text a style; the transparent one keeps it plain.
      child: _HeroText(text: text, style: style),
    );
  }

  static Widget _shuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    final from = (fromContext.widget as Hero).child as _HeroText;
    final to = (toContext.widget as Hero).child as _HeroText;
    // The route's animation runs from the row (0) to the page (1) both ways:
    // on a pop it runs back down, so the ends swap with the direction.
    final row = direction == HeroFlightDirection.push ? from : to;
    final page = direction == HeroFlightDirection.push ? to : from;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => _blend(row, page, animation.value),
    );
  }

  /// The title [t] of the way from [row] to [page]. One family is blended
  /// outright; two families (Manrope in a row, Lora on a page) cannot be, so
  /// the two are drawn at the blended size and cross-faded.
  static Widget _blend(_HeroText row, _HeroText page, double t) {
    final blended = TextStyle.lerp(row.style, page.style, t) ?? page.style;
    if (row.style.fontFamily == page.style.fontFamily) {
      return _HeroText(text: page.text, style: blended);
    }
    TextStyle inFamilyOf(TextStyle own) => blended.copyWith(
      fontFamily: own.fontFamily,
      fontFamilyFallback: own.fontFamilyFallback,
      fontVariations: own.fontVariations,
      fontWeight: own.fontWeight,
    );
    return Stack(
      children: [
        Opacity(
          opacity: 1 - t,
          child: _HeroText(text: row.text, style: inFamilyOf(row.style)),
        ),
        Opacity(
          opacity: t,
          child: _HeroText(text: page.text, style: inFamilyOf(page.style)),
        ),
      ],
    );
  }
}

class _HeroText extends StatelessWidget {
  const _HeroText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      // A word wider than the title's box shrinks the type instead of being
      // cut in two ("Златоус" and "т" at a large text size).
      child: WordFitText(text, style: style),
    );
  }
}
