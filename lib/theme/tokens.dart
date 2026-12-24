import 'package:flutter/material.dart';

/// Design tokens of the "Киновар" redesign that are not colours: spacing,
/// radii, type sizes and motion. Colours live in [AppColors] (app_theme.dart)
/// because they change with the theme; these never do.

/// The horizontal margin every screen keeps.
const double kPageMargin = 20;

/// Spacing scale.
abstract final class AppSpace {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

/// Corner radii.
abstract final class AppRadius {
  /// Icon tiles and the calendar's day tiles.
  static const double tile = 14;

  /// Small cards and rows.
  static const double row = 18;

  /// Cards.
  static const double card = 22;

  /// Large cards (the two on the Откриј tab).
  static const double bigCard = 26;

  /// The hero card on the day page.
  static const double hero = 28;

  /// Pills and buttons: always fully round.
  static const double pill = 999;
}

/// The type scale, in logical pixels. Body text is never below [body].
abstract final class AppType {
  static const double caption = 12;
  static const double small = 13;
  static const double body = 15;
  static const double lead = 17;
  static const double title = 20;
  static const double headline = 24;
  static const double display = 32;
  static const double hero = 38;
}

/// Heights of the controls.
abstract final class AppSize {
  /// Smallest thing a finger is asked to hit: 48, Android's minimum (iOS asks
  /// for 44, which this also meets).
  static const double touch = 48;

  /// The primary pill button.
  static const double primaryButton = 58;

  /// A bordered round icon button.
  static const double circleButton = 46;

  /// The tab bar without the bottom safe area.
  static const double tabBarContent = 64;
}

/// Durations and curves. One easing for almost everything; the two springy
/// curves are kept for the tab pill and for things that pop in.
abstract final class AppMotion {
  /// A press or a toggle.
  static const Duration press = Duration(milliseconds: 200);

  /// A tab change.
  static const Duration tab = Duration(milliseconds: 500);

  /// A sheet or a dialog.
  static const Duration sheet = Duration(milliseconds: 450);

  /// A staggered entrance on the welcome screens.
  static const Duration entrance = Duration(milliseconds: 700);

  /// The easing of everything that is not a spring.
  static const Curve ease = Curves.easeOutCubic;

  /// The tab pill: overshoots a little and settles.
  static const Curve spring = Cubic(.3, 1.35, .5, 1);

  /// The bell and cross pop, and the chips that grow when chosen.
  static const Curve pop = Cubic(.3, 1.5, .5, 1);

  /// True when the phone asks for no animation.
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// [d], or nothing at all when the phone asks for no animation.
  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}
