import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
// latest_all, not latest: latest leaves out link names such as Europe/Skopje,
// which is what Macedonian phones report. The lookup failed, tz.local stayed
// UTC, and a notification set for 9:02 arrived at 11:02.
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../data/mk_feast_names.dart';
import '../data/orthodox_calendar.dart';
import '../data/orthocal_engine/orthocal_engine.dart';
import '../data/saint_repository.dart';
import '../models/calendar.dart';
import '../models/orthocal.dart';
import 'app_error.dart';
import 'app_preferences.dart';

class NotificationService {
  NotificationService._();

  static const String _channelId = 'pravoslaven_daily_channel';
  static const int _notificationId = 12345;

  /// How many days ahead are scheduled, one notification each. Every day
  /// names different saints, so a single repeating notification would keep
  /// showing the first day's text. Topped up on every launch; iOS allows at
  /// most 64 pending notifications.
  // ponytail: someone who does not open the app for this many days stops
  // getting notifications; a background task could top them up if that matters.
  static const int _daysAhead = 30;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  static Future<bool> ensurePermission() async {
    final android = _android;
    if (android != null) {
      // Only ask for the standard notification permission. Redirecting to
      // Android's "Alarms & reminders" settings for exact alarms pulls people
      // out of the app with no clear way back, and a daily morning reminder
      // does not need to-the-second exactness.
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios =
        _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  static Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    await _setLocalTimezone();

    const androidInit = AndroidInitializationSettings(
      '@drawable/ic_notification',
    );
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      ),
    );

    _initialized = true;

    // Not awaited: working out a month of saints should not hold up launch.
    scheduleDaily().catchError((Object error, StackTrace stack) {
      reportAppError(error, stack, context: 'notification scheduling');
    });
  }

  static Future<void> _setLocalTimezone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (error, stack) {
      // The phone's zone has no name the database knows: take a zone at the
      // phone's current offset rather than one fixed place, so a phone abroad
      // still gets its notification at the hour it shows.
      reportAppError(error, stack, context: 'timezone init');
      tz.setLocalLocation(_phoneOffsetLocation(DateTime.now()));
    }
  }

  /// A zone at [now]'s offset, preferring one with the same abbreviation
  /// ("CEST") so it also changes for daylight saving on the same day.
  static tz.Location _phoneOffsetLocation(DateTime now) {
    final zones = tz.timeZoneDatabase.locations.values;
    bool sameOffset(tz.Location l) =>
        l.currentTimeZone.offset == now.timeZoneOffset;
    return zones
            .where(
              (l) =>
                  sameOffset(l) &&
                  l.currentTimeZone.abbreviation == now.timeZoneName,
            )
            .firstOrNull ??
        zones.where(sameOffset).firstOrNull ??
        tz.UTC;
  }

  static Future<void> _queue = Future.value();

  /// Replaces the scheduled notifications with ones for the current settings,
  /// or clears them when the notification is off. Runs one at a time, so the
  /// launch-time top-up cannot interleave with a change made in settings.
  static Future<void> scheduleDaily() {
    final run = _queue.then((_) => _scheduleDaily());
    _queue = run.catchError((_) {});
    return run;
  }

  static Future<void> _scheduleDaily() async {
    await _plugin.cancelAll();
    final settings = await AppPreferences.loadNotificationSettings();
    if (!settings.enabled) return;

    final now = tz.TZDateTime.now(tz.local);
    var first = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      settings.hour,
      settings.minute,
    );
    if (!first.isAfter(now)) {
      first = first.add(const Duration(days: 1));
    }

    for (var i = 0; i < _daysAhead; i++) {
      // Built from the calendar date, not first + i days, so the time of day
      // stays put across daylight-saving changes.
      final scheduledDate = tz.TZDateTime(
        tz.local,
        first.year,
        first.month,
        first.day + i,
        settings.hour,
        settings.minute,
      );
      final content = await _dailyContent(
        DateTime(scheduledDate.year, scheduledDate.month, scheduledDate.day),
      );
      await _plugin.zonedSchedule(
        id: _notificationId + i,
        title: content.title,
        body: content.body,
        scheduledDate: scheduledDate,
        notificationDetails: _details(content.bigText),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'daily_calendar',
      );
    }
  }

  static NotificationDetails _details(String bigText) => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Кандило',
      channelDescription: 'Дневно известување со светителите и постот за денот',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      styleInformation: BigTextStyleInformation(bigText),
    ),
    iOS: const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  /// What the notification for [day] will say: its title and its text, as
  /// the settings sheet shows it before the reader saves.
  static Future<({String title, String body})> previewFor(DateTime day) async {
    final content = await _dailyContent(day);
    return (title: content.title, body: content.bigText);
  }

  static Future<({String title, String body, String bigText})> _dailyContent(
    DateTime day,
  ) async {
    final orthocalDay = await OrthocalOfflineEngine.dayFor(
      day.year,
      day.month,
      day.day,
    );

    // Name the day the way the calendar screen does. The lectionary and the
    // MPC disagree about a third of the time, and the lectionary's own titles
    // are English ones put through the translation table, which is how the
    // notification came to read "Саш од Богородица" for the feast the app
    // itself calls "Празник на појасот на Пресвета Богородица". Where the MPC
    // keeps the day, its list wins here exactly as it does on screen.
    final repository = await SaintRepository.load();
    final mpc =
        orthocalDay == null
            ? const <String>[]
            : [
              for (final saint in repository.commemorationsOn(
                orthocalDay.year,
                orthocalDay.month,
                orthocalDay.day,
                day,
              ))
                saint.name,
            ];

    final saints = <String>[];
    if (mpc.isNotEmpty) {
      for (final name in MkFeastNames.dedupe(mpc)) {
        if (!saints.contains(name)) saints.add(name);
        if (saints.length >= 2) break;
      }
    } else {
      for (final saint in orthocalDay?.saints ?? const <String>[]) {
        final name = repository.lectionaryName(saint) ?? saint;
        if (!saints.contains(name)) saints.add(name);
        if (saints.length >= 2) break;
      }
    }
    final fastingLine = fastingLineFor(
      day,
      monastic: await AppPreferences.monasticFasting() ? orthocalDay : null,
    );
    final title = saints.isNotEmpty ? saints.first : 'Кандило';
    final extraSaints = saints.skip(1).join('\n');
    final bigText = [
      if (extraSaints.isNotEmpty) extraSaints,
      fastingLine,
    ].join('\n');
    return (
      title: title,
      body: extraSaints.isNotEmpty ? extraSaints : fastingLine,
      bigText: bigText.isEmpty ? fastingLine : bigText,
    );
  }

  /// The fast as the calendar screen states it. The lectionary's fast fields
  /// follow other rules and list what a feast relaxes even on days that are
  /// not fast days at all, which is how the notification came to announce
  /// "fish, wine and oil allowed" on an ordinary Thursday the screen calls
  /// "Нема пост". The MPC rules in OrthodoxCalendar are what the screen shows,
  /// or with the monastic setting on, the Typikon's rule from [monastic].
  static String fastingLineFor(DateTime day, {OrthocalDay? monastic}) {
    final state = OrthodoxCalendar.getCalendarState(day, monastic: monastic);
    return state.fastType == FastType.noFast
        ? state.fastType.displayName
        : '${state.fastType.displayName} · ${state.fastName}';
  }
}
