import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_preferences.dart';
import '../services/notification_service.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';

/// "HH:MM", as the Откриј tab and the sheet show a time.
String formatNotificationTime(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// The hours offered as one tap; any other time is set on the wheel.
const List<int> kQuickNotificationHours = [7, 8, 9, 20];

/// Asks the phone for permission to notify. A seam for tests.
typedef PermissionRequest = Future<bool> Function();

/// Saves [settings] and reschedules the notifications.
Future<void> _saveAndSchedule(DailyNotificationSettings settings) async {
  await AppPreferences.saveNotificationSettings(settings);
  await NotificationService.scheduleDaily();
}

/// Switches the daily notification on or off from its row. Switching it on
/// asks the phone for permission first; refused, it stays off and a note
/// says how to allow it in the phone's settings. Returns the settings now in
/// force, or null when nothing changed.
Future<DailyNotificationSettings?> setDailyNotificationEnabled(
  BuildContext context,
  DailyNotificationSettings current,
  bool enabled, {
  PermissionRequest? requestPermission,
  Future<void> Function(DailyNotificationSettings settings)? save,
}) async {
  if (enabled &&
      !await (requestPermission ?? NotificationService.ensurePermission)()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'Известувањата се исклучени за апликацијата во поставките на '
              'телефонот.',
            ),
            action: SnackBarAction(
              label: 'Поставки',
              onPressed:
                  () => launchUrl(
                    Uri.parse('app-settings:'),
                  ).catchError((_) => false),
            ),
          ),
        );
    }
    return null;
  }
  final settings = current.copyWith(enabled: enabled);
  await (save ?? _saveAndSchedule)(settings);
  return settings;
}

/// Opens the time picker for the daily notification: a tap on a common hour
/// or the wheel, and what tomorrow's notification will say. „Зачувај“ saves
/// the time and reschedules; on or off is the row's switch, not this sheet.
/// Returns the settings now in force, or null when the reader backed out.
Future<DailyNotificationSettings?> pickDailyNotificationTime(
  BuildContext context,
  DailyNotificationSettings current, {
  Future<({String title, String body})> Function(DateTime day)? preview,
}) {
  return showAppSheet<DailyNotificationSettings>(
    context: context,
    builder:
        (_) => DailyNotificationSheet(
          current: current,
          preview: preview ?? NotificationService.previewFor,
        ),
  );
}

class DailyNotificationSheet extends StatefulWidget {
  const DailyNotificationSheet({
    super.key,
    required this.current,
    required this.preview,
    this.save,
  });

  final DailyNotificationSettings current;
  final Future<({String title, String body})> Function(DateTime day) preview;

  /// Saves and reschedules; replaced in tests.
  final Future<void> Function(DailyNotificationSettings settings)? save;

  @override
  State<DailyNotificationSheet> createState() => _DailyNotificationSheetState();
}

class _DailyNotificationSheetState extends State<DailyNotificationSheet> {
  late int _hour = widget.current.hour;
  // The wheel turns in steps of five minutes.
  late int _minute = (widget.current.minute ~/ 5) * 5;

  /// Bumped when a quick hour is tapped, so the wheel jumps to it.
  int _wheelRound = 0;
  bool _saving = false;

  late final Future<({String title, String body})> _tomorrow = () {
    final now = DateTime.now();
    return widget.preview(DateTime(now.year, now.month, now.day + 1));
  }();

  void _setQuickHour(int hour) {
    HapticFeedback.selectionClick();
    setState(() {
      _hour = hour;
      _minute = 0;
      _wheelRound++;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final settings = widget.current.copyWith(hour: _hour, minute: _minute);
    await (widget.save ?? _saveAndSchedule)(settings);
    if (mounted) Navigator.of(context).pop(settings);
  }

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    final time = formatNotificationTime(_hour, _minute);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Време на известувањето',
            style: headingTextStyle(AppType.title, color: c.ink),
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          'Едно известување секој ден: празникот, светителите и постот.',
          style: uiTextStyle(AppType.small, color: c.inkSecondary, height: 1.4),
        ),
        const SizedBox(height: AppSpace.l),
        // The common hours side by side, one row.
        Row(
          children: [
            for (final (i, h) in kQuickNotificationHours.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpace.s),
              Expanded(
                child: AppChip(
                  label: formatNotificationTime(h, 0),
                  selected: _hour == h && _minute == 0,
                  onTap: () => _setQuickHour(h),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpace.s),
        _TimeWheel(
          key: ValueKey(_wheelRound),
          hour: _hour,
          minute: _minute,
          onChanged:
              (h, m) => setState(() {
                _hour = h;
                _minute = m;
              }),
        ),
        const SizedBox(height: AppSpace.m),
        _Preview(
          time: time,
          enabled: widget.current.enabled,
          content: _tomorrow,
        ),
        const SizedBox(height: AppSpace.xl),
        PillButton(label: 'Зачувај', onPressed: _saving ? null : _save),
        const SizedBox(height: AppSpace.s),
        PillButton(
          label: 'Откажи',
          tone: PillTone.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Hours and minutes on two wheels, 24-hour, minutes in fives.
class _TimeWheel extends StatelessWidget {
  const _TimeWheel({
    super.key,
    required this.hour,
    required this.minute,
    required this.onChanged,
  });

  final int hour;
  final int minute;
  final void Function(int hour, int minute) onChanged;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return Semantics(
      label: 'Време на известувањето: ${formatNotificationTime(hour, minute)}',
      child: SizedBox(
        height: 150,
        child: CupertinoTheme(
          data: CupertinoThemeData(
            brightness: Theme.of(context).brightness,
            textTheme: CupertinoTextThemeData(
              dateTimePickerTextStyle: uiTextStyle(22, color: c.ink),
            ),
          ),
          child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.time,
            use24hFormat: true,
            minuteInterval: 5,
            initialDateTime: DateTime(2000, 1, 1, hour, minute),
            onDateTimeChanged: (t) {
              HapticFeedback.selectionClick();
              onChanged(t.hour, t.minute);
            },
          ),
        ),
      ),
    );
  }
}

/// What tomorrow's notification will say, set as a notification.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.time,
    required this.enabled,
    required this.content,
  });

  final String time;

  /// Off, it says what would come, once switched on.
  final bool enabled;
  final Future<({String title, String body})> content;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          enabled
              ? 'Утре во $time ќе стигне:'
              : 'Кога е вклучено, утре во $time би стигнало:',
          style: uiTextStyle(AppType.caption, color: c.muted),
        ),
        const SizedBox(height: AppSpace.xs),
        FutureBuilder<({String title, String body})>(
          future: content,
          builder: (context, snapshot) {
            final data = snapshot.data;
            return AppCard(
              color: c.page,
              radius: 18,
              padding: const EdgeInsets.all(AppSpace.m),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      AppIcons.kandilo,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpace.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data?.title ?? 'Кандило',
                          style: uiTextStyle(
                            AppType.small,
                            weight: 700,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          data?.body ?? '…',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: uiTextStyle(
                            AppType.small,
                            color: c.inkSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
