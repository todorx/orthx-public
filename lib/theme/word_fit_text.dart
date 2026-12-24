import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Text that wraps between words and never inside one.
///
/// A plain [Text] cuts a word that is wider than the line wherever it runs out
/// of room: "декември" becomes "декемв" and "ри" at a large text size or next
/// to other controls. Here, when the widest word does not fit the width it is
/// given, the type shrinks until it does, down to [minScale] of its size. Past
/// that the word is cut, as it is in [Text], rather than made unreadably small.
class WordFitText extends StatelessWidget {
  const WordFitText(
    this.data, {
    super.key,
    required this.style,
    this.textAlign,
    this.maxLines,
    this.minScale = 0.55,
  });

  final String data;
  final TextStyle style;
  final TextAlign? textAlign;
  final int? maxLines;

  /// The smallest share of [style]'s size the type may shrink to.
  final double minScale;

  static final RegExp _space = RegExp(r'\s+');

  @override
  Widget build(BuildContext context) {
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final words = data.split(_space).where((w) => w.isNotEmpty).toList();
    final baseSize = resolved.fontSize ?? 14.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        var size = baseSize;
        if (available.isFinite && words.isNotEmpty) {
          double widest(double fontSize) {
            var most = 0.0;
            for (final word in words) {
              final painter = TextPainter(
                text: TextSpan(
                  text: word,
                  style: resolved.copyWith(fontSize: fontSize),
                ),
                textDirection: direction,
                textScaler: scaler,
                maxLines: 1,
              )..layout();
              most = math.max(most, painter.width);
              painter.dispose();
            }
            return most;
          }

          var width = widest(size);
          // Width is not exactly proportional to size, so refine a few times.
          for (var i = 0; i < 3 && width > available; i++) {
            size = math.max(
              baseSize * minScale,
              size * available / width * 0.99,
            );
            width = widest(size);
          }
        }
        return Text(
          data,
          style: style.copyWith(fontSize: size),
          textAlign: textAlign,
          maxLines: maxLines,
        );
      },
    );
  }
}
