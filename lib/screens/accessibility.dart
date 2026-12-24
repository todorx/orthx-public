import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/app_preferences.dart';
import '../services/read_aloud.dart';
import '../shell_scope.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import 'discover_screen.dart' show SettingsSwitchCard;

/// The app's text sizes, on top of whatever the phone is set to. Asked for by
/// readers who could not read the small print and did not know the phone has
/// a setting of its own.
const List<(double, String)> kTextScales = [
  (1.0, 'Нормален'),
  (1.15, 'Поголем'),
  (1.3, 'Голем'),
  (1.5, 'Најголем'),
];

/// The chosen size, read by the app's root to scale every text in it.
final ValueNotifier<double> appTextScale = ValueNotifier(1.0);

/// The strongest-contrast palette, for low vision.
final ValueNotifier<bool> highContrast = ValueNotifier(false);

Future<void> setHighContrast(bool on) async {
  highContrast.value = on;
  await AppPreferences.setHighContrast(on);
}

/// Sets every text in the dyslexia-friendly font and keeps the choice.
Future<void> setDyslexicFont(bool on) async {
  dyslexicFont.value = on;
  await AppPreferences.setDyslexicFont(on);
}

/// Reads every accessibility choice saved by the reader. A preference that
/// cannot be read leaves its default rather than stopping the app.
Future<void> loadAccessibility() async {
  appTextScale.value = await AppPreferences.textScale().catchError((_) => 1.0);
  highContrast.value = await AppPreferences.highContrast().catchError(
    (_) => false,
  );
  dyslexicFont.value = await AppPreferences.dyslexicFont().catchError(
    (_) => false,
  );
}

/// Applies [scale] at once and keeps it for the next launch.
Future<void> setAppTextScale(double scale) async {
  appTextScale.value = scale;
  await AppPreferences.setTextScale(scale);
}

/// [child] with every text in it scaled by [appTextScale], on top of the
/// phone's own text size.
class AppTextScale extends StatelessWidget {
  const AppTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: appTextScale,
    builder: (context, scale, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(
          textScaler: TextScaler.linear(media.textScaler.scale(1) * scale),
        ),
        child: child!,
      );
    },
    child: child,
  );
}

String textScaleName(double scale) =>
    kTextScales
        .firstWhere((s) => s.$1 == scale, orElse: () => kTextScales.first)
        .$2;

/// Four buttons, each an "А" at the size it sets. The text around them grows
/// as soon as one is tapped, so the choice is made by eye.
class TextSizeChooser extends StatelessWidget {
  const TextSizeChooser({
    super.key,
    required this.scale,
    required this.onChanged,
  });

  final double scale;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = manuscriptOf(context);
    return Row(
      children: [
        for (final (value, name) in kTextScales)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Semantics(
                selected: value == scale,
                label: 'Текст: $name',
                button: true,
                onTap: () => onChanged(value),
                excludeSemantics: true,
                child: OutlinedButton(
                  onPressed: () => onChanged(value),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    padding: EdgeInsets.zero,
                    backgroundColor:
                        value == scale ? tokens.accent : Colors.transparent,
                    foregroundColor:
                        value == scale ? tokens.onAccent : tokens.ink,
                    side: BorderSide(color: tokens.rule),
                  ),
                  // Drawn at a fixed size, unscaled: each button shows the
                  // step it stands for, not the step already chosen. The
                  // step's name sits under the letter, so the four are not a
                  // row of unlabelled "А".
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'А',
                        textScaler: TextScaler.noScaling,
                        style: appTextStyle(family: fontBody, size: 16 * value),
                      ),
                      Text(
                        name,
                        textScaler: TextScaler.noScaling,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: appTextStyle(family: fontBody, size: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The four reading speeds as buttons, the chosen one filled.
class ReadingSpeedChooser extends StatelessWidget {
  const ReadingSpeedChooser({
    super.key,
    required this.rate,
    required this.onChanged,
  });

  final double rate;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = manuscriptOf(context);
    return Row(
      children: [
        for (final (value, name) in ReadAloud.speeds)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Semantics(
                selected: value == rate,
                label: 'Брзина на читање: $name',
                button: true,
                onTap: () => onChanged(value),
                excludeSemantics: true,
                child: OutlinedButton(
                  onPressed: () => onChanged(value),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    backgroundColor:
                        value == rate ? tokens.accent : Colors.transparent,
                    foregroundColor:
                        value == rate ? tokens.onAccent : tokens.ink,
                    side: BorderSide(color: tokens.rule),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      maxLines: 1,
                      style: uiTextStyle(AppType.small, weight: 600),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The "Читање на глас" part of the sheet: the switch that shows or hides
/// every listen button, and the speed. Only where the app has a voice (iOS and Android).
class ReadAloudSettings extends StatelessWidget {
  const ReadAloudSettings({super.key, this.reader});

  /// The app's reader unless a test gives another.
  final ReadAloud? reader;

  @override
  Widget build(BuildContext context) {
    final reader = this.reader ?? ReadAloud.instance;
    if (!reader.isSupported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([reader, reader.enabled]),
      builder: (context, _) {
        final on = reader.enabled.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpace.l),
            Semantics(
              header: true,
              child: Text(
                'Читање на глас',
                style: uiTextStyle(AppType.body, weight: 600),
              ),
            ),
            const SizedBox(height: AppSpace.s),
            SettingsSwitchCard(
              title: 'Копче „Слушај“',
              subtitle: 'Молитвите и Библијата на глас',
              value: on,
              onChanged: reader.setEnabled,
            ),
            if (on) ...[
              const SizedBox(height: AppSpace.m),
              Text(
                'Брзина на читање',
                style: uiTextStyle(AppType.small, color: context.colors.muted),
              ),
              const SizedBox(height: AppSpace.s),
              ReadingSpeedChooser(rate: reader.rate, onChanged: reader.setRate),
            ],
          ],
        );
      },
    );
  }
}

/// "Текст: Нормален · Висок контраст: исклучен", under the Пристапност card.
String accessibilitySummary() =>
    'Текст: ${textScaleName(appTextScale.value)} · '
    'Висок контраст: ${highContrast.value ? 'вклучен' : 'исклучен'}'
    '${dyslexicFont.value ? ' · Фонт за дислексија: вклучен' : ''}';

/// The round button of the Денес header that opens the accessibility sheet.
class AccessibilityButton extends StatelessWidget {
  const AccessibilityButton({super.key});

  @override
  Widget build(BuildContext context) => CircleIconButton(
    icon: Icons.accessibility_new,
    label: 'Пристапност',
    onTap: () => showAccessibilitySheet(context),
  );
}

/// The "Пристапност" sheet, opened by the Денес header button and by the card
/// in Откриј: text size, high contrast, dyslexia font, dark theme and reading aloud, each
/// applied at once and kept, through the same state as anywhere else.
Future<void> showAccessibilitySheet(BuildContext context) {
  // Outside the shell (a test of one screen) the theme is held by the sheet.
  final shell = ShellScope.maybeOf(context);
  final local = ValueNotifier<bool>(false);
  final ValueListenable<bool> dark = shell?.isDark ?? local;
  void setDark(bool on) {
    if (shell != null) {
      shell.onToggleDark(on);
    } else {
      local.value = on;
    }
  }

  return showAppSheet<void>(
    context: context,
    builder:
        (sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Пристапност',
                style: headingTextStyle(AppType.title),
              ),
            ),
            const SizedBox(height: AppSpace.l),
            Semantics(
              header: true,
              child: Text(
                'Големина на текстот',
                style: uiTextStyle(AppType.body, weight: 600),
              ),
            ),
            const SizedBox(height: AppSpace.s),
            ValueListenableBuilder<double>(
              valueListenable: appTextScale,
              builder:
                  (context, scale, _) =>
                      TextSizeChooser(scale: scale, onChanged: setAppTextScale),
            ),
            const SizedBox(height: AppSpace.l),
            ValueListenableBuilder<bool>(
              valueListenable: highContrast,
              builder:
                  (context, on, _) => SettingsSwitchCard(
                    title: 'Висок контраст',
                    subtitle: 'Црн текст на бела подлога',
                    value: on,
                    onChanged: setHighContrast,
                  ),
            ),
            const SizedBox(height: AppSpace.s),
            ValueListenableBuilder<bool>(
              valueListenable: dyslexicFont,
              builder:
                  (context, on, _) => SettingsSwitchCard(
                    title: 'Фонт за дислексија',
                    subtitle: 'Посебен фонт за полесно читање',
                    value: on,
                    onChanged: setDyslexicFont,
                  ),
            ),
            const SizedBox(height: AppSpace.s),
            ValueListenableBuilder<bool>(
              valueListenable: dark,
              builder:
                  (context, on, _) => SettingsSwitchCard(
                    title: 'Темна тема',
                    subtitle: 'За читање навечер',
                    value: on,
                    onChanged: setDark,
                  ),
            ),
            const ReadAloudSettings(),
            const SizedBox(height: AppSpace.xl),
            PillButton(
              label: 'Готово',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
  );
}
