import 'package:flutter/services.dart';

import 'app_error.dart';

/// Keeps the Bible text out of screenshots, screen recordings and the
/// recent-apps preview while any screen showing it is on screen.
///
/// The Macedonian Bible Association's permission covers reading the text in the
/// app, not capturing it. The native side lives in MainActivity.kt (Android:
/// FLAG_SECURE plus a black cover for the recent-apps screen) and
/// AppDelegate.swift (iOS: a secure layer plus a cover for the app switcher).
///
/// Counted rather than on/off, because two holders overlap: "Отвори во
/// Библија" switches to the Bible tab before the reading dialog it came from
/// has finished closing, and the dialog's release must not unprotect the tab.
class ScreenProtection {
  ScreenProtection._();

  static const MethodChannel _channel = MethodChannel(
    'orthx/screen_protection',
  );

  static int _holders = 0;

  /// Whether protection is currently requested. Exposed for tests.
  static bool get isProtected => _holders > 0;

  static void acquire() {
    if (_holders++ == 0) _set(true);
  }

  static void release() {
    assert(_holders > 0, 'ScreenProtection.release without acquire');
    if (_holders == 0) return;
    if (--_holders == 0) _set(false);
  }

  static Future<void> _set(bool protect) async {
    try {
      await _channel.invokeMethod<void>('setProtected', protect);
    } on MissingPluginException {
      // Widget tests and platforms without the native handler.
    } catch (e, stack) {
      reportAppError(e, stack, context: 'ScreenProtection.setProtected');
    }
  }
}
