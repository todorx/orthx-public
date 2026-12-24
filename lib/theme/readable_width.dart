import 'package:flutter/widgets.dart';

/// Keeps a screen to a readable column on a wide display (an iPad), centred
/// on the page colour behind it. On a phone it changes nothing.
///
/// The column is also what the screen is told the display measures, so a
/// layout that divides the width (the week strip, the month grid) divides the
/// column rather than the whole iPad.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child});

  final Widget child;

  /// About the width of a large phone held sideways, which keeps the cards
  /// and the reading text at a comfortable line length.
  static const double maxWidth = 760;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= maxWidth) return child;
        final media = MediaQuery.of(context);
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: maxWidth,
            height: constraints.maxHeight,
            child: MediaQuery(
              data: media.copyWith(size: Size(maxWidth, media.size.height)),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
