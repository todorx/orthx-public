import 'package:flutter/material.dart';

import 'tokens.dart';

/// "Киновар" -- the app's design system.
///
/// Warm paper ground, white cards with a hairline, one red (cinnabar) that is
/// used sparingly. Headings, scripture, lives and prayers are set in a serif;
/// buttons, labels and settings in the UI face. Sizes, spacing, radii and
/// motion are in tokens.dart; the colours, which change with the theme, are
/// here.

export 'tokens.dart';

// --- Fonts -------------------------------------------------------------------

/// The UI face: buttons, labels, tab bar, settings. A variable font
/// (weights 200-800).
///
/// To change the family: declare it in pubspec.yaml, change this one string
/// and the weight limit in [_maxWeight]; nothing else names the family.
const String fontUi = 'Manrope';

/// The serif: headings, scripture, lives, prayers. A variable font (weights
/// 400-700).
const String fontSerif = 'Lora';

/// The face for readers with dyslexia, which replaces both families above
/// while [dyslexicFont] is on. Regular and bold only, not variable; its
/// Cyrillic includes the Macedonian letters (Ѓ Ќ Ѕ Љ Њ Џ).
const String fontDyslexic = 'OpenDyslexic';

/// Whether every text is set in [fontDyslexic]. Set by the accessibility
/// sheet, read by [appTextStyle] and [buildAppTheme]; the app's root rebuilds
/// the theme when it changes.
final ValueNotifier<bool> dyslexicFont = ValueNotifier(false);

/// The heaviest weight each variable family has on its axis.
int _maxWeight(String family) => family == fontSerif ? 700 : 800;

/// A [TextStyle] whose weight is reliable with a variable font: it sets both
/// `fontWeight` and the `wght` axis, so 500/600/700 render heavier whether or
/// not the engine maps fontWeight onto the axis. Use this, not a bare
/// TextStyle, for anything that is not regular weight.
///
/// [weight] is a CSS-style number (400, 500, 600, 700); it is held to what the
/// family's axis offers.
TextStyle appTextStyle({
  required String family,
  required double size,
  int weight = 400,
  Color? color,
  double? height,
  double? letterSpacing,
  FontStyle? fontStyle,
}) {
  final w = weight.clamp(400, _maxWeight(family));
  final dyslexic = dyslexicFont.value;
  return TextStyle(
    fontFamily: dyslexic ? fontDyslexic : family,
    fontSize: size,
    fontWeight: FontWeight.values[(w ~/ 100) - 1],
    // The dyslexia face has no weight axis; its bold is its own file.
    fontVariations: dyslexic ? null : [FontVariation('wght', w.toDouble())],
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    fontStyle: fontStyle,
  );
}

/// [appTextStyle] in the UI face.
TextStyle uiTextStyle(
  double size, {
  int weight = 400,
  Color? color,
  double? height,
  double? letterSpacing,
}) => appTextStyle(
  family: fontUi,
  size: size,
  weight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);

/// [appTextStyle] in the heading face (the serif).
TextStyle headingTextStyle(
  double size, {
  int weight = 700,
  Color? color,
  double? height,
  double? letterSpacing,
}) => appTextStyle(
  family: fontDisplay,
  size: size,
  weight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);

/// Heading face: the serif.
const String fontDisplay = fontSerif;

/// Reading face (prose). Alias of [fontSerif].
const String fontBody = fontSerif;

/// Small labels. Alias of [fontUi].
const String fontLabel = fontUi;

// --- Colours kept for the fasting dots and the Bible's book colours ----------

const Color crimsonPrimary = Color(0xFFC3060C);
const Color crimsonLight = Color(0xFFC2402D);
const Color goldPrimary = Color(0xFFD4AF37);
const Color goldLight = Color(0xFFF1D87E);
const Color dairyFastColor = Color(0xFF5A8F76);

/// The colours of the current theme. Read them with [manuscriptOf] or
/// `context.colors`.
///
/// Names from the earlier "Ракопис" design (`raised`, `rule`, `accent`,
/// `heading`, `inkBody` ...) remain as getters onto the new colours, so
/// screens not yet rebuilt compile and take the new palette. New code uses
/// the primary names.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.onPrimary,
    required this.primaryText,
    required this.primaryPressed,
    required this.primaryTint,
    required this.page,
    required this.surface,
    required this.ink,
    required this.inkSecondary,
    required this.muted,
    required this.line,
    required this.lineStrong,
    required this.softLine,
    required this.chip,
  });

  /// The red as a fill: buttons, the filled card, the selected switch. White
  /// text goes on it in every theme.
  final Color primary;
  final Color onPrimary;

  /// The red as text or an icon on the page or on a card: darker on light
  /// grounds (#A80509), lighter on dark ones (#FF6B66), so it stays legible.
  final Color primaryText;

  /// Pressed state of [primary].
  final Color primaryPressed;

  /// The pale red behind a selected tab, an icon tile, a today marker.
  final Color primaryTint;

  /// Page ground.
  final Color page;

  /// Cards, the tab bar, sheets.
  final Color surface;

  /// Main text.
  final Color ink;

  /// Secondary text.
  final Color inkSecondary;

  /// Captions, inactive tabs, chevrons.
  final Color muted;

  /// The 1px border of cards and the hairline above the tab bar.
  final Color line;

  /// The border of an unselected chip and of a switch that is off.
  final Color lineStrong;

  /// A divider inside a card.
  final Color softLine;

  /// The ground of chips and small tiles.
  final Color chip;

  // --- Names from the earlier design, kept as aliases ------------------------

  /// Slightly raised ground. Now the card surface.
  Color get raised => surface;

  /// Ground that stands in for an image.
  Color get hatchGround => chip;
  Color get hatchLine => line;

  /// Running prose. Now the main ink.
  Color get inkBody => ink;

  /// The old divider colour.
  Color get rule => line;

  /// The red used as text or an icon.
  Color get accent => primaryText;

  /// What goes on a fill of [accent]: white on the dark red of the light
  /// themes, near-black on the pale red of the dark ones.
  Color get onAccent =>
      primaryText.computeLuminance() > 0.3
          ? const Color(0xFF2A0506)
          : const Color(0xFFFFFFFF);

  /// A heading's colour. Headings are ink now.
  Color get heading => ink;

  /// Gold is gone from the palette; kept only for the Bible's book marks.
  Color get gold => goldPrimary;

  @override
  AppColors copyWith({
    Color? primary,
    Color? onPrimary,
    Color? primaryText,
    Color? primaryPressed,
    Color? primaryTint,
    Color? page,
    Color? surface,
    Color? ink,
    Color? inkSecondary,
    Color? muted,
    Color? line,
    Color? lineStrong,
    Color? softLine,
    Color? chip,
  }) {
    return AppColors(
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryText: primaryText ?? this.primaryText,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      primaryTint: primaryTint ?? this.primaryTint,
      page: page ?? this.page,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      lineStrong: lineStrong ?? this.lineStrong,
      softLine: softLine ?? this.softLine,
      chip: chip ?? this.chip,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      primaryText: l(primaryText, other.primaryText),
      primaryPressed: l(primaryPressed, other.primaryPressed),
      primaryTint: l(primaryTint, other.primaryTint),
      page: l(page, other.page),
      surface: l(surface, other.surface),
      ink: l(ink, other.ink),
      inkSecondary: l(inkSecondary, other.inkSecondary),
      muted: l(muted, other.muted),
      line: l(line, other.line),
      lineStrong: l(lineStrong, other.lineStrong),
      softLine: l(softLine, other.softLine),
      chip: l(chip, other.chip),
    );
  }

  static const AppColors light = AppColors(
    primary: Color(0xFFC3060C),
    onPrimary: Color(0xFFFFFFFF),
    primaryText: Color(0xFFA80509),
    primaryPressed: Color(0xFFA80509),
    primaryTint: Color(0xFFFBE6E4),
    page: Color(0xFFFAF6EF),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF1C1512),
    inkSecondary: Color(0xFF5E534C),
    muted: Color(0xFF6B5F58),
    line: Color(0xFFE9E1D6),
    lineStrong: Color(0xFFD9CFC2),
    softLine: Color(0xFFF0E9DF),
    chip: Color(0xFFEFE8DD),
  );

  static const AppColors dark = AppColors(
    // The filled red stays the same so white text on it keeps its contrast.
    primary: Color(0xFFC3060C),
    onPrimary: Color(0xFFFFFFFF),
    primaryText: Color(0xFFFF6B66),
    primaryPressed: Color(0xFFA80509),
    primaryTint: Color(0xFF3B1C1A),
    page: Color(0xFF171110),
    surface: Color(0xFF221917),
    ink: Color(0xFFF4ECE6),
    inkSecondary: Color(0xFFC9BDB4),
    muted: Color(0xFFAD9F96),
    line: Color(0xFF3A2E2A),
    lineStrong: Color(0xFF4F403A),
    softLine: Color(0xFF2D231F),
    chip: Color(0xFF2E2421),
  );

  /// Black on white, red darkened until it reads as clearly as the ink, and
  /// every grey moved toward the ink.
  static const AppColors lightHighContrast = AppColors(
    primary: Color(0xFFA80509),
    onPrimary: Color(0xFFFFFFFF),
    primaryText: Color(0xFF8F0408),
    primaryPressed: Color(0xFF7A0306),
    primaryTint: Color(0xFFF6D6D3),
    page: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF000000),
    inkSecondary: Color(0xFF2E2E2E),
    muted: Color(0xFF3A3A3A),
    line: Color(0xFF000000),
    lineStrong: Color(0xFF000000),
    softLine: Color(0xFF595959),
    chip: Color(0xFFEDEDED),
  );

  static const AppColors darkHighContrast = AppColors(
    primary: Color(0xFFC3060C),
    onPrimary: Color(0xFFFFFFFF),
    primaryText: Color(0xFFFF9A96),
    primaryPressed: Color(0xFFA80509),
    primaryTint: Color(0xFF3B1C1A),
    page: Color(0xFF000000),
    surface: Color(0xFF0D0D0D),
    ink: Color(0xFFFFFFFF),
    inkSecondary: Color(0xFFE6E6E6),
    muted: Color(0xFFD0D0D0),
    line: Color(0xFFFFFFFF),
    lineStrong: Color(0xFFFFFFFF),
    softLine: Color(0xFFA6A6A6),
    chip: Color(0xFF1F1F1F),
  );
}

/// The colours of the current theme.
AppColors manuscriptOf(BuildContext context) =>
    Theme.of(context).extension<AppColors>() ?? AppColors.light;

/// `context.colors` -- the same as [manuscriptOf].
extension AppColorsContext on BuildContext {
  AppColors get colors => manuscriptOf(this);
}

ColorScheme _scheme(AppColors c, Brightness brightness) => ColorScheme(
  brightness: brightness,
  primary: c.primary,
  onPrimary: c.onPrimary,
  secondary: c.primaryText,
  onSecondary: c.onAccent,
  tertiary: c.primaryPressed,
  onTertiary: Colors.white,
  surface: c.page,
  onSurface: c.ink,
  surfaceContainerHighest: c.surface,
  onSurfaceVariant: c.inkSecondary,
  error:
      brightness == Brightness.dark
          ? const Color(0xFFFF8A80)
          : const Color(0xFFB3261E),
  onError: brightness == Brightness.dark ? Colors.black : Colors.white,
  outline: c.lineStrong,
  outlineVariant: c.line,
  shadow: Colors.black,
  inverseSurface: c.ink,
  onInverseSurface: c.page,
  inversePrimary: c.primaryText,
  surfaceTint: Colors.transparent,
);

ThemeData buildAppTheme({required bool darkTheme, bool highContrast = false}) {
  final tokens = switch ((darkTheme, highContrast)) {
    (false, false) => AppColors.light,
    (true, false) => AppColors.dark,
    (false, true) => AppColors.lightHighContrast,
    (true, true) => AppColors.darkHighContrast,
  };
  final scheme = _scheme(
    tokens,
    darkTheme ? Brightness.dark : Brightness.light,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: tokens.page,
    fontFamily: dyslexicFont.value ? fontDyslexic : fontUi,
    fontFamilyFallback: const ['Roboto'],
  );

  TextStyle serif(
    double size, {
    Color? color,
    double height = 1.25,
    int weight = 700,
  }) => headingTextStyle(
    size,
    weight: weight,
    height: height,
    color: color ?? tokens.ink,
  );
  TextStyle ui(
    double size, {
    Color? color,
    double height = 1.4,
    FontWeight weight = FontWeight.w400,
    double letterSpacing = 0,
  }) => uiTextStyle(
    size,
    weight: weight.value,
    height: height,
    letterSpacing: letterSpacing,
    color: color ?? tokens.ink,
  );

  const pillShape = StadiumBorder();

  return base.copyWith(
    extensions: [tokens],
    scaffoldBackgroundColor: tokens.page,
    canvasColor: tokens.page,
    dividerColor: tokens.line,
    dividerTheme: DividerThemeData(color: tokens.line, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.page,
      foregroundColor: tokens.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: serif(AppType.title),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: tokens.line),
      ),
      titleTextStyle: serif(AppType.title),
      contentTextStyle: ui(
        AppType.body,
        color: tokens.inkSecondary,
        height: 1.5,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tokens.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.hero),
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: tokens.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: tokens.line),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: pillShape,
      selectedColor: tokens.ink,
      backgroundColor: tokens.surface,
      side: BorderSide(color: tokens.lineStrong),
      labelStyle: ui(AppType.body, weight: FontWeight.w600),
      secondaryLabelStyle: ui(
        AppType.body,
        weight: FontWeight.w600,
        color: tokens.page,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: tokens.primary,
        foregroundColor: tokens.onPrimary,
        shape: pillShape,
        minimumSize: const Size(64, 48),
        textStyle: ui(AppType.lead, weight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: tokens.ink,
        side: BorderSide(color: tokens.lineStrong),
        shape: pillShape,
        minimumSize: const Size(64, 48),
        textStyle: ui(AppType.body, weight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: tokens.primaryText,
        shape: pillShape,
        minimumSize: const Size(64, 48),
        textStyle: ui(AppType.body, weight: FontWeight.w600),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected)
                ? tokens.primary
                : tokens.lineStrong,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: tokens.ink,
      contentTextStyle: ui(AppType.body, color: tokens.page),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.row),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: tokens.primaryText,
    ),
    iconTheme: IconThemeData(color: tokens.ink),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: tokens.primaryText,
      selectionColor: tokens.primaryTint,
    ),
    textTheme: base.textTheme.copyWith(
      displayLarge: serif(AppType.hero, height: 1.12),
      displayMedium: serif(AppType.display, height: 1.15),
      displaySmall: serif(AppType.headline),
      headlineLarge: serif(AppType.display, height: 1.15),
      headlineMedium: serif(AppType.headline),
      headlineSmall: serif(AppType.title),
      titleLarge: serif(AppType.title),
      titleMedium: serif(AppType.lead),
      titleSmall: ui(AppType.body, weight: FontWeight.w600),
      bodyLarge: appTextStyle(
        family: fontSerif,
        size: AppType.lead,
        height: 1.7,
        color: tokens.ink,
      ),
      bodyMedium: ui(AppType.body, height: 1.5),
      bodySmall: ui(AppType.small, color: tokens.inkSecondary, height: 1.45),
      labelLarge: ui(AppType.body, weight: FontWeight.w600),
      labelMedium: ui(
        AppType.small,
        weight: FontWeight.w600,
        letterSpacing: 1.2,
        color: tokens.muted,
      ),
      labelSmall: ui(
        AppType.caption,
        weight: FontWeight.w600,
        color: tokens.muted,
      ),
    ),
  );
}
