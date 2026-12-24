import 'package:flutter/material.dart';

/// A text whose first letter is set large, in the serif and in [capColor],
/// spanning [lines] lines of the body, as in a manuscript. The text beside the
/// cap wraps at the narrower width; what follows it runs the full width.
///
/// Leading punctuation or a quote ("„Блажен си") goes with the letter. A text
/// with no letter, or too short to fill [lines] lines beside the cap, is set
/// plainly (with its first letter in [capColor] when it has one).
///
/// A screen reader gets the whole text as one label, whatever the split.
class DropCapText extends StatelessWidget {
  const DropCapText(
    this.text, {
    super.key,
    required this.style,
    required this.capColor,
    this.lines = 3,
  });

  final String text;
  final TextStyle style;
  final Color capColor;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final layout = layoutDropCap(
              text: text,
              style: style,
              maxWidth: constraints.maxWidth,
              scaler: scaler,
              lines: lines,
            );
            final cap = layout.cap;
            if (layout.plain || cap == null) {
              return Text.rich(
                TextSpan(
                  children: [
                    if (cap != null)
                      TextSpan(
                        text: cap,
                        style: style.copyWith(
                          color: capColor,
                          fontStyle: FontStyle.normal,
                          fontWeight: FontWeight.w700,
                          fontVariations: const [FontVariation('wght', 700)],
                        ),
                      ),
                    TextSpan(text: layout.beside),
                  ],
                ),
                style: style,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: layout.blockHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        top: layout.capTop,
                        child: Text(
                          cap,
                          textScaler: TextScaler.noScaling,
                          style: style.copyWith(
                            fontSize: layout.capFontSize,
                            fontWeight: FontWeight.w700,
                            fontStyle: FontStyle.normal,
                            fontVariations: const [FontVariation('wght', 700)],
                            color: capColor,
                            height: 1,
                          ),
                        ),
                      ),
                      Positioned(
                        left: layout.capWidth,
                        right: 0,
                        top: 0,
                        child: Text(layout.beside, style: style),
                      ),
                    ],
                  ),
                ),
                if (layout.below.isNotEmpty) Text(layout.below, style: style),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// How a text is split for a drop cap.
class DropCapLayout {
  const DropCapLayout({
    required this.cap,
    required this.beside,
    required this.below,
    required this.plain,
    this.capFontSize = 0,
    this.capWidth = 0,
    this.capTop = 0,
    this.blockHeight = 0,
    this.besideLines = 0,
  });

  /// The cap with any punctuation before it; null when the text has no letter.
  final String? cap;

  /// The text beside the cap (the whole text, after the cap, when [plain]).
  final String beside;

  /// The text under it, at the full width.
  final String below;

  /// Whether the text is set without a drop.
  final bool plain;

  final double capFontSize;

  /// The width the cap takes, with its gap.
  final double capWidth;

  /// Where the cap's box starts, from the top of the block beside it.
  final double capTop;

  /// The height of the lines beside the cap.
  final double blockHeight;

  /// How many lines run beside the cap: the lines asked for, and one more when
  /// the cap's letter hangs below its baseline further than the last line has
  /// room for (Д, Ц, Щ, Џ in Lora).
  final int besideLines;
}

/// How far below the baseline the letters of Lora reach, as a fraction of the
/// em, for those that hang by more than a bowl's overshoot. Read off the glyph
/// outlines of assets/fonts/Lora-Variable.ttf at weight 700 (yMin of each
/// glyph); the capitals Д Ц Щ Џ reach 0.18 em, Ф 0.05.
const Map<String, double> _descentEm = {
  'Д': 0.178,
  'Ц': 0.177,
  'Щ': 0.177,
  'Џ': 0.177,
  'Ф': 0.054,
  'д': 0.183,
  'ц': 0.183,
  'щ': 0.183,
  'џ': 0.183,
  'р': 0.255,
  'у': 0.271,
  'ф': 0.255,
  'ј': 0.271,
  'ђ': 0.234,
  'ў': 0.271,
  'Q': 0.218,
};

/// How far below its baseline the cap's letter reaches, in em.
double capDescentEm(String cap) {
  if (cap.isEmpty) return 0;
  return _descentEm[String.fromCharCode(cap.runes.last)] ?? 0;
}

/// The cap of [text], with the punctuation and white space before its first
/// letter, and the rest. The cap is null when the text has no letter.
({String? cap, String rest}) splitDropCap(String text) {
  final match = RegExp(
    r'^[^\p{L}\p{N}]*[\p{L}\p{N}]',
    unicode: true,
  ).firstMatch(text);
  if (match == null) return (cap: null, rest: text);
  // Leading white space is not part of the cap.
  final cap = match.group(0)!.trimLeft();
  return (cap: cap, rest: text.substring(match.end));
}

/// Works out the split of [text] for a drop cap [lines] lines deep at
/// [maxWidth], and where the cap goes. Pure layout, no widgets: the tests ask
/// it directly.
DropCapLayout layoutDropCap({
  required String text,
  required TextStyle style,
  required double maxWidth,
  required TextScaler scaler,
  int lines = 3,
}) {
  final parts = splitDropCap(text);
  final cap = parts.cap;
  if (cap == null || !maxWidth.isFinite || maxWidth <= 0) {
    return DropCapLayout(cap: null, beside: text, below: '', plain: true);
  }
  final rest = parts.rest;
  TextPainter painter(String s, TextStyle st, double width) {
    final p = TextPainter(
      text: TextSpan(text: s, style: st),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: width);
    return p;
  }

  // One line of the body: its height, and where its baseline is.
  final probe = painter('Ag', style, double.infinity);
  final lineHeight = probe.height;
  final baseline = probe.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  final bodySize = scaler.scale(style.fontSize ?? 16);

  // The cap reaches from the top of the first line's capitals down to the
  // baseline of the last line it spans. A capital is about 0.7 em tall.
  const capHeightRatio = 0.7;
  final span = (lines - 1) * lineHeight + bodySize * capHeightRatio;
  final capFontSize = span / capHeightRatio;
  final capStyle = style.copyWith(
    fontSize: capFontSize,
    fontWeight: FontWeight.w700,
    fontStyle: FontStyle.normal,
    fontVariations: const [FontVariation('wght', 700)],
    height: 1,
  );
  final capPainter = TextPainter(
    text: TextSpan(text: cap, style: capStyle),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout();
  final capBaseline = capPainter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  final capWidth = capPainter.width + 2;
  // The cap sits on the baseline of line [lines]. A letter that hangs below
  // its baseline further than the room under that line's baseline would run
  // into the line below, so one more line is set beside it.
  final capDescent = capDescentEm(cap) * capFontSize;
  final besideLines =
      capDescent > (lineHeight - baseline) + 0.5 ? lines + 1 : lines;
  final narrow = maxWidth - capWidth;
  // No room for text beside the cap: set plainly.
  if (narrow < bodySize * 6) {
    return DropCapLayout(cap: cap, beside: rest, below: '', plain: true);
  }

  final body = painter(rest, style, narrow);
  final metrics = body.computeLineMetrics();
  if (metrics.length < besideLines) {
    return DropCapLayout(cap: cap, beside: rest, below: '', plain: true);
  }
  final last = metrics[besideLines - 1];
  final inLast = body.getPositionForOffset(
    Offset(0, last.baseline - last.ascent / 2),
  );
  final end = body.getLineBoundary(inLast).end.clamp(0, rest.length);
  var below = rest.substring(end);
  // A hard line break that ends the last line is consumed by it.
  if (below.startsWith('\n')) below = below.substring(1);
  return DropCapLayout(
    cap: cap,
    beside: rest.substring(0, end).trimRight(),
    below: below,
    plain: false,
    capFontSize: capFontSize,
    capWidth: capWidth,
    capTop: baseline + (lines - 1) * lineHeight - capBaseline,
    blockHeight: besideLines * lineHeight,
    besideLines: besideLines,
  );
}
