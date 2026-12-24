import 'package:shared_preferences/shared_preferences.dart';

/// App settings.
class AppPreferences {
  static const _darkModeKey = 'dark_mode';
  static const _additionalReadingsKey = 'additional_readings';
  static const _monasticFastingKey = 'monastic_fasting';
  static const _onboardedKey = 'onboarded';
  static const _textScaleKey = 'text_scale';
  static const _bibleBookKey = 'bible_book';
  static const _bibleChapterKey = 'bible_chapter';
  static const _bibleFontSizeKey = 'bible_font_size';

  /// High contrast. The key once held "Обичен фонт" (true meaning plain
  /// headings), so whoever chose that starts with high contrast on.
  static const _highContrastKey = 'high_contrast';

  static const _dyslexicFontKey = 'dyslexic_font';

  static const _notifEnabledKey = 'daily_notification_enabled';
  static const _notifHourKey = 'daily_notification_hour';
  static const _notifMinuteKey = 'daily_notification_minute';

  static Future<SharedPreferences> get _prefs async =>
      await SharedPreferences.getInstance();

  static Future<bool> isDarkMode() async {
    final prefs = await _prefs;
    return prefs.getBool(_darkModeKey) ?? false;
  }

  static Future<void> setDarkMode(bool enabled) async {
    final prefs = await _prefs;
    await prefs.setBool(_darkModeKey, enabled);
  }

  static Future<bool> showAdditionalReadings() async {
    final prefs = await _prefs;
    return prefs.getBool(_additionalReadingsKey) ?? false;
  }

  static Future<void> setShowAdditionalReadings(bool enabled) async {
    final prefs = await _prefs;
    await prefs.setBool(_additionalReadingsKey, enabled);
  }

  /// The monastic rule of fasting rather than the one kept in the world.
  static Future<bool> monasticFasting() async {
    final prefs = await _prefs;
    return prefs.getBool(_monasticFastingKey) ?? false;
  }

  static Future<void> setMonasticFasting(bool enabled) async {
    final prefs = await _prefs;
    await prefs.setBool(_monasticFastingKey, enabled);
  }

  /// The app's own text size, on top of the phone's: 1 leaves the phone's
  /// as it is.
  static Future<double> textScale() async {
    final prefs = await _prefs;
    return prefs.getDouble(_textScaleKey) ?? 1.0;
  }

  static Future<void> setTextScale(double scale) async {
    final prefs = await _prefs;
    await prefs.setDouble(_textScaleKey, scale);
  }

  /// The book and chapter the Bible tab was last left at, or null before
  /// anything has been read.
  static Future<(int, int)?> bibleLastPosition() async {
    final prefs = await _prefs;
    final book = prefs.getInt(_bibleBookKey);
    final chapter = prefs.getInt(_bibleChapterKey);
    if (book == null || chapter == null) return null;
    return (book, chapter);
  }

  static Future<void> setBibleLastPosition(int book, int chapter) async {
    final prefs = await _prefs;
    await prefs.setInt(_bibleBookKey, book);
    await prefs.setInt(_bibleChapterKey, chapter);
  }

  /// The size of the Bible's text, or null for the default.
  static Future<double?> bibleFontSize() async {
    final prefs = await _prefs;
    return prefs.getDouble(_bibleFontSizeKey);
  }

  static Future<void> setBibleFontSize(double size) async {
    final prefs = await _prefs;
    await prefs.setDouble(_bibleFontSizeKey, size);
  }

  static Future<bool> highContrast() async =>
      (await _prefs).getBool(_highContrastKey) ?? false;

  static Future<void> setHighContrast(bool on) async =>
      (await _prefs).setBool(_highContrastKey, on);

  /// The dyslexia-friendly font. Off unless chosen.
  static Future<bool> dyslexicFont() async =>
      (await _prefs).getBool(_dyslexicFontKey) ?? false;

  static Future<void> setDyslexicFont(bool on) async =>
      (await _prefs).setBool(_dyslexicFontKey, on);

  static const _readAloudKey = 'read_aloud_enabled';
  static const _readAloudRateKey = 'read_aloud_rate';

  /// Whether the listen buttons are shown. On unless turned off.
  static Future<bool> readAloudEnabled() async =>
      (await _prefs).getBool(_readAloudKey) ?? true;

  static Future<void> setReadAloudEnabled(bool on) async =>
      (await _prefs).setBool(_readAloudKey, on);

  /// The reading speed, 1 being the voice's own.
  static Future<double> readAloudRate() async =>
      (await _prefs).getDouble(_readAloudRateKey) ?? 1.0;

  static Future<void> setReadAloudRate(double rate) async =>
      (await _prefs).setDouble(_readAloudRateKey, rate);

  /// Whether the first-run welcome has been seen. Someone who turned the
  /// daily notification on before the welcome existed has nothing to learn
  /// from it, so they count as having seen it.
  static Future<bool> isOnboarded() async {
    final prefs = await _prefs;
    return (prefs.getBool(_onboardedKey) ?? false) ||
        (prefs.getBool(_notifEnabledKey) ?? false);
  }

  static Future<void> setOnboarded() async {
    final prefs = await _prefs;
    await prefs.setBool(_onboardedKey, true);
  }

  static Future<DailyNotificationSettings> loadNotificationSettings() async {
    final prefs = await _prefs;
    return DailyNotificationSettings(
      enabled: prefs.getBool(_notifEnabledKey) ?? false,
      hour: (prefs.getInt(_notifHourKey) ?? 9).clamp(0, 23),
      minute: (prefs.getInt(_notifMinuteKey) ?? 0).clamp(0, 59),
    );
  }

  static Future<void> saveNotificationSettings(
    DailyNotificationSettings settings,
  ) async {
    final prefs = await _prefs;
    await prefs.setBool(_notifEnabledKey, settings.enabled);
    await prefs.setInt(_notifHourKey, settings.hour);
    await prefs.setInt(_notifMinuteKey, settings.minute);
  }
}

class DailyNotificationSettings {
  const DailyNotificationSettings({
    this.enabled = false,
    this.hour = 9,
    this.minute = 0,
  });

  final bool enabled;
  final int hour;
  final int minute;

  DailyNotificationSettings copyWith({bool? enabled, int? hour, int? minute}) {
    return DailyNotificationSettings(
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }
}
