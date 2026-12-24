import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What the app shell offers the screens inside it.
///
/// A screen that wants to send the reader to the settings (an old gear in the
/// Денес header) calls [ShellScope.openDiscover]; outside the shell, as in a
/// widget test of a single screen, it does nothing.
class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.isDark,
    required this.onToggleDark,
    required this.onOpenDiscover,
    required this.onOpenToday,
    required super.child,
  });

  /// Whether the dark theme is on; the one source the accessibility sheet and
  /// the Откриј tab share.
  final ValueListenable<bool> isDark;

  /// Turns the dark theme on or off.
  final ValueChanged<bool> onToggleDark;

  /// Jumps to the Откриј tab.
  final VoidCallback onOpenDiscover;

  /// Jumps to the Денес tab.
  final VoidCallback onOpenToday;

  static ShellScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellScope>();

  /// Jumps to the Откриј tab, or does nothing outside the shell.
  static void openDiscover(BuildContext context) =>
      maybeOf(context)?.onOpenDiscover();

  /// Jumps to the Денес tab, or does nothing outside the shell. The Календар
  /// tab calls it after it has selected a day.
  static void openToday(BuildContext context) =>
      maybeOf(context)?.onOpenToday();

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}
