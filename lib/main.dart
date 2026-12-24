import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/accessibility.dart';
import 'services/app_error.dart';
import 'services/app_preferences.dart';
import 'services/notification_service.dart';
import 'services/read_aloud.dart';
import 'services/third_party_licenses.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    reportAppError(error, stack, context: 'uncaught zone error');
    return true;
  };
  await initializeDateFormatting('mk');
  registerReadAloudLicenses();
  // A notification failure must not keep the app from opening.
  try {
    await NotificationService.initialize();
  } catch (error, stack) {
    reportAppError(error, stack, context: 'notification init');
  }
  runApp(const PravoslavenApp());
  // The voice loads in the background, so the listen buttons are ready by
  // the time a prayer is opened.
  ReadAloud.instance.ensureReady().then((_) => _readAloudSelfTest());
}

/// `flutter run --dart-define=READ_ALOUD_SELFTEST=true` in a debug build
/// writes a sentence read by the voice to read_aloud_selftest.wav in the
/// app's tmp (iOS) or cache (Android) folder, to check the voice.
Future<void> _readAloudSelfTest() async {
  if (!kDebugMode || !const bool.fromEnvironment('READ_ALOUD_SELFTEST')) {
    return;
  }
  try {
    final path = await ReadAloud.instance.debugSynthesizeToFile(
      'Оче наш, Кој си на небесата, да се свети името Твое.',
      'read_aloud_selftest.wav',
    );
    debugPrint('READ_ALOUD_SELFTEST wrote $path');
  } catch (error) {
    debugPrint('READ_ALOUD_SELFTEST failed: $error');
  }
}

class PravoslavenApp extends StatefulWidget {
  const PravoslavenApp({super.key});

  @override
  State<PravoslavenApp> createState() => _PravoslavenAppState();
}

class _PravoslavenAppState extends State<PravoslavenApp> {
  bool _isDark = false;

  /// Null until the preferences are read, so neither the welcome nor the
  /// calendar flashes up only to be replaced by the other.
  bool? _onboarded;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final dark = await AppPreferences.isDarkMode();
    await loadAccessibility();
    // Unreadable preferences must not leave the app on a blank page.
    final onboarded = await AppPreferences.isOnboarded().catchError(
      (_) => true,
    );
    if (mounted) {
      setState(() {
        _isDark = dark;
        _onboarded = onboarded;
      });
    }
  }

  Future<void> _setDarkMode(bool value) async {
    setState(() => _isDark = value);
    await AppPreferences.setDarkMode(value);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([highContrast, dyslexicFont]),
      builder: (context, _) => _app(highContrast.value),
    );
  }

  Widget _app(bool contrast) {
    return MaterialApp(
      title: 'Православен',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(darkTheme: false, highContrast: contrast),
      darkTheme: buildAppTheme(darkTheme: true, highContrast: contrast),
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      // Macedonian for the framework's own words too: the time picker's
      // buttons and 24-hour clock, "Затвори" on a sheet, the copy menu.
      locale: const Locale('mk'),
      supportedLocales: const [Locale('mk')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => AppTextScale(child: child!),
      home: switch (_onboarded) {
        null => const SizedBox.shrink(),
        false => OnboardingScreen(
          onDone: () => setState(() => _onboarded = true),
        ),
        true => HomeShell(isDark: _isDark, onToggleDark: _setDarkMode),
      },
    );
  }
}
