import 'package:flutter/material.dart';

import '../data/great_feasts.dart';
import 'app_theme.dart';

/// The rank of a day's service, as the red and black marks of a church
/// calendar print it. The app shows only the great feasts ([ofDate]), the one
/// rank the MPC's calendar and every other agree on; the other marks are
/// drawn but have no source in MPC practice (see `isGreatFeast`).
enum TypikonRank {
  /// A black half-disc with three dots above it: the service with six
  /// stichera.
  sixStichera('служба со шест стихири'),

  /// The same mark in red: the service with the great doxology.
  doxology('служба со големо славословие'),

  /// A red cross: the polyeleos.
  polyeleos('полиелеј'),

  /// A red cross in a half-circle open upward: the all-night vigil.
  vigil('бдение'),

  /// A red cross in a circle: a great feast.
  greatFeast('голем празник');

  const TypikonRank(this.spoken);

  /// What a screen reader says of the sign.
  final String spoken;

  /// The rank the app marks on [date]: a great feast, or nothing.
  static TypikonRank? ofDate(DateTime date) =>
      isGreatFeast(date) ? TypikonRank.greatFeast : null;

  /// How a day of this rank is said in a day's label: "празник со бдение".
  String get dayLabel => switch (this) {
    TypikonRank.sixStichera || TypikonRank.doxology => spoken,
    TypikonRank.polyeleos => 'празник со полиелеј',
    TypikonRank.vigil => 'празник со бдение',
    TypikonRank.greatFeast => 'голем празник',
  };
}

/// The typikon sign of [rank], drawn as a vector in a [size] square: cinnabar,
/// except the six-stichera mark, which is the ink colour. Pass [color] to draw
/// every sign in one colour (white on the red day card).
///
/// By default it names itself to a screen reader; pass [semanticLabel] to
/// change that, or [excludeSemantics] where the text around it says the rank.
class TypikonSign extends StatelessWidget {
  const TypikonSign({
    super.key,
    required this.rank,
    this.size = 16,
    this.color,
    this.semanticLabel,
    this.excludeSemantics = false,
  });

  final TypikonRank rank;
  final double size;
  final Color? color;
  final String? semanticLabel;
  final bool excludeSemantics;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final drawn =
        color ?? (rank == TypikonRank.sixStichera ? c.ink : c.primaryText);
    final sign = CustomPaint(
      size: Size.square(size),
      painter: TypikonSignPainter(rank, drawn),
    );
    if (excludeSemantics) return ExcludeSemantics(child: sign);
    return Semantics(
      label: semanticLabel ?? rank.spoken,
      image: true,
      excludeSemantics: true,
      child: sign,
    );
  }
}

/// The small cinnabar cross under a feast day's number in the month grid,
/// and beside „Празник“ in its legend. Its foot is longer than its arms and
/// its bar set high, so at this size it reads as a cross and not as a plus
/// sign. Purely a mark; the day's label says the feast.
class FeastCross extends StatelessWidget {
  const FeastCross({super.key, this.size = 10, this.color});

  final double size;

  /// Defaults to the cinnabar of the feast's number.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _FeastCrossPainter(color ?? context.colors.primaryText),
      ),
    );
  }
}

class _FeastCrossPainter extends CustomPainter {
  const _FeastCrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final dx = (size.width - s) / 2;
    final dy = (size.height - s) / 2;
    final stroke =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.17).clamp(1.4, 4.0)
          ..strokeCap = StrokeCap.butt;
    // The upright from top to foot, and the bar a third of the way down.
    canvas.drawLine(
      Offset(dx + 0.5 * s, dy + 0.04 * s),
      Offset(dx + 0.5 * s, dy + 0.96 * s),
      stroke,
    );
    canvas.drawLine(
      Offset(dx + 0.2 * s, dy + 0.34 * s),
      Offset(dx + 0.8 * s, dy + 0.34 * s),
      stroke,
    );
  }

  @override
  bool shouldRepaint(_FeastCrossPainter old) => old.color != color;
}

/// Paints one sign in the unit square scaled to the canvas.
class TypikonSignPainter extends CustomPainter {
  const TypikonSignPainter(this.rank, this.color);

  final TypikonRank rank;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    final stroke =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.14).clamp(1.2, 4.0)
          ..strokeCap = StrokeCap.butt;
    final fill = Paint()..color = color;

    // A Greek cross: four arms of equal length, centred on (cx, cy).
    void cross(double cx, double cy, double arm) {
      canvas.drawLine(
        Offset((cx - arm) * s, cy * s),
        Offset((cx + arm) * s, cy * s),
        stroke,
      );
      canvas.drawLine(
        Offset(cx * s, (cy - arm) * s),
        Offset(cx * s, (cy + arm) * s),
        stroke,
      );
    }

    switch (rank) {
      case TypikonRank.sixStichera:
      case TypikonRank.doxology:
        // A half-disc, its flat side up, under three dots in a row.
        final r = 0.4 * s;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(0.5 * s, 0.5 * s), radius: r),
          0,
          3.141592653589793,
          true,
          fill,
        );
        final dot = (s * 0.075).clamp(0.9, 3.0);
        for (final x in const [0.25, 0.5, 0.75]) {
          canvas.drawCircle(Offset(x * s, 0.24 * s), dot, fill);
        }
      case TypikonRank.polyeleos:
        cross(0.5, 0.5, 0.4);
      case TypikonRank.vigil:
        // The bowl, open upward, with the cross standing in it.
        canvas.drawArc(
          Rect.fromCircle(center: Offset(0.5 * s, 0.46 * s), radius: 0.4 * s),
          0,
          3.141592653589793,
          false,
          stroke,
        );
        cross(0.5, 0.36, 0.3);
      case TypikonRank.greatFeast:
        canvas.drawCircle(Offset(0.5 * s, 0.5 * s), 0.43 * s, stroke);
        cross(0.5, 0.5, 0.25);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TypikonSignPainter old) =>
      old.rank != rank || old.color != color;
}
