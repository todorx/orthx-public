import 'package:intl/intl.dart';

import '../models/calendar.dart';
import '../models/orthocal.dart';
import 'orthocal_engine/calendar_math.dart';

/// Orthodox church calendar logic.
class OrthodoxCalendar {
  /// Macedonian saints whose day carries their name as a heading. A
  /// commemoration the heading restates is normally left out of the day's
  /// list; these stay in it, because the list is the only way to open a
  /// saint's life and troparion.
  static const Set<String> saintHeadings = {
    'Свети Наум Охридски',
    'Преподобен Наум Охридски Чудотворец',
    'Преподобен Гаврил Лесновски',
    'Светиот маченик Георгиј Кратовски',
    'Упокоение на Свети Кирил Солунски',
    'Преподобен Јоаким Осоговски',
    'Светиот маченик Анастасиј (Спасо) Радовишки',
    'Светата великомаченичка Злата Мегленска',
    'Преподобен Прохор Пчински',
    'Собор на сите македонски Светители',
  };

  /// The days of the Nativity fast on which a feast gives the fast at least
  /// this much, by church (Julian) month and day, read from the MPC's table
  /// of the rule for the faithful for 2026/27 (28 November to 6 January).
  /// The weekday sets the day's fast; a feast here only raises it, and never
  /// past what is listed. The rank of a feast cannot be worked out: the MPC
  /// prints none, and the lectionary's follow the OCA and disagree with the
  /// table (a rank 3 stays strict on 2 and 16 December, a rank 2 gives fish
  /// on 11 and 25 December). Check this list against each year's table.
  ///
  /// The values are ordered strict < oil < fish by [FastType.index], which
  /// the comparison in [getCalendarState] relies on.
  static const Map<int, FastType> _nativityFeastFloor = {
    1121: FastType.fishFast, // Воведение на Пресвета Богородица
    1125: FastType.fishFast, // Св. Климент Охридски
    1126: FastType.oilFast, // Преп. Алимпиј Столпник
    1128: FastType.fishFast, // Св. Тивериополски свеш. мч-ци
    1205: FastType.fishFast, // Св. Сава Осветен, Нектариј Битолски
    1212: FastType.fishFast, // Св. Спиридон Чудотворец
    1217: FastType.oilFast, // Св. пр. Даниил и тримата момци
    1223: FastType.fishFast, // Преп. Наум Охридски
    1224: FastType.oilFast, // Бадник
  };

  /// Calculate Orthodox Easter (Veligden) Gregorian Date for any year.
  static DateTime getOrthodoxEaster(int year) {
    final a = year % 19;
    final b = year % 4;
    final c = year % 7;
    final d = (19 * a + 15) % 30;
    final e = (2 * b + 4 * c + 6 * d + 6) % 7;
    final f = d + e;

    // Julian Easter Day is March (22 + f)
    final julianDay = 22 + f;

    // Convert Julian date to Gregorian: Add 13 days (for 1900 to 2099)
    final gregorianDayOfMarch = julianDay + 13;

    if (gregorianDayOfMarch <= 31) {
      return DateTime(year, 3, gregorianDayOfMarch);
    } else {
      var dayInApril = gregorianDayOfMarch - 31;
      if (dayInApril <= 30) {
        return DateTime(year, 4, dayInApril);
      } else {
        final dayInMay = dayInApril - 30;
        return DateTime(year, 5, dayInMay);
      }
    }
  }

  /// Get calendar details for any Gregorian date.
  ///
  /// The fast follows the rule kept in the world: the MPC's calendar for the
  /// faithful. Pass the lectionary's [monastic] day to have the monastic rule
  /// of the Typikon instead, which the lectionary records.
  static DailyCalendarState getCalendarState(
    DateTime date, {
    OrthocalDay? monastic,
  }) {
    // Normalize to midnight to avoid time-of-day comparison artifacts.
    date = DateTime(date.year, date.month, date.day);
    final year = date.year;
    final easter = getOrthodoxEaster(year);

    // Calculate important movable dates
    final cleanWeekStart = addDays(easter, -48); // Clean Monday
    final palmSunday = addDays(easter, -7);
    final petrovdenPostStart = addDays(easter, 57); // Monday after All Saints

    // Check fixed fast seasons (Gregorian dates). The Nativity fast is the
    // forty days from 28 November to Бадник; 27 November (Св. Филип) is the
    // заговезни before it and 7 January is Божиќ itself, which this range
    // used to take in and give a Wednesday or Friday fast.
    final isNativityLent =
        _isDateInRange(date, DateTime(year, 11, 28), DateTime(year, 12, 31)) ||
        _isDateInRange(date, DateTime(year, 1, 1), DateTime(year, 1, 6));

    final isDormitionLent = date.month == 8 && date.day >= 14 && date.day <= 27;

    final isGreatLent =
        _isSameOrAfter(date, cleanWeekStart) && date.isBefore(easter);

    final petrovdenYearLimit = DateTime(year, 7, 12);
    final isPetrovdenLent =
        _isSameOrAfter(date, petrovdenPostStart) &&
        date.isBefore(petrovdenYearLimit);

    // Determine fast category and naming
    var fastType = FastType.noFast;
    var fastName = 'Мрсен ден';

    final dayOfWeek = date.weekday; // 1 = Monday, ..., 7 = Sunday

    if (isGreatLent) {
      fastName = 'Велигденски Пост (Велик Пост)';
      fastType = switch (date) {
        _ when _isSameDay(date, addDays(easter, -2)) =>
          FastType.strictFast, // Велики Петок
        _ when _isSameDay(date, addDays(easter, -1)) =>
          FastType.strictFast, // Велика Сабота
        _ when (dayOfWeek == 6 || dayOfWeek == 7) =>
          FastType.oilFast, // Weekends of Lent
        // Цветници, and Благовец on 7 April wherever in Lent it falls. It
        // was looked for 33 days after Clean Monday, which is no fixed date.
        _
            when _isSameDay(date, palmSunday) ||
                (date.month == 4 && date.day == 7) =>
          FastType.fishFast,
        _ => FastType.strictFast,
      };
    } else if (isDormitionLent) {
      fastName = 'Богородичен Пост';
      fastType = switch (date) {
        _ when date.day == 19 => FastType.fishFast, // Preobraženie (Aug 19)
        _ when (dayOfWeek == 6 || dayOfWeek == 7) => FastType.oilFast,
        _ => FastType.strictFast,
      };
    } else if (isPetrovdenLent) {
      fastName = 'Петровденски Пост (Апостолски)';
      fastType = switch (dayOfWeek) {
        3 || 5 => FastType.strictFast, // Wed, Fri
        1 || 2 || 4 => FastType.oilFast, // Mon, Tue, Thu
        _ => FastType.fishFast, // Sat, Sun
      };
    } else if (isNativityLent) {
      fastName = 'Божиќен Пост (Филипов)';
      // One rule from 28 November to Бадник, as the MPC's table of the rule
      // for the faithful prints it: no stricter days from 20 December on.
      final byWeekday = switch (dayOfWeek) {
        6 || 7 => FastType.fishFast, // Sat, Sun
        1 || 2 || 4 => FastType.oilFast, // Mon, Tue, Thu
        _ => FastType.strictFast, // Wed, Fri
      };
      final (_, julianMonth, julianDay) = gregorianToJulian(
        date.year,
        date.month,
        date.day,
      );
      final floor = _nativityFeastFloor[julianMonth * 100 + julianDay];
      fastType =
          floor != null && floor.index > byWeekday.index ? floor : byWeekday;
    } else {
      // One-day fasts
      final isOneDayFast =
          (date.month == 1 && date.day == 18) || // Vodokrst (Jan 18)
          (date.month == 9 && date.day == 11) || // Usekovanie (Sep 11)
          (date.month == 9 && date.day == 27); // Krstovden (Sep 27)

      // The week after Meatfare Sunday, Forgiveness Sunday included: no meat,
      // dairy and fish allowed every day, Wednesday and Friday too.
      final isCheesefareWeek =
          _isSameOrAfter(date, addDays(easter, -55)) &&
          !date.isAfter(addDays(easter, -49));

      if (isOneDayFast) {
        fastName = 'Еднодневен строг пост';
        fastType = FastType.strictFast;
      } else if (isCheesefareWeek) {
        fastName = 'Сирна (Сиропусна) седмица';
        fastType = FastType.dairyFast;
      } else {
        // Regular Wed/Fri fasts. In the world these are kept with fish, as
        // the faithful in Macedonia keep them; the monastic setting gives the
        // Typikon's dry eating instead. The long fasts keep their own rules.
        final isCompactWeek = _isCompactWeek(date, easter);
        if ((dayOfWeek == 3 || dayOfWeek == 5) && !isCompactWeek) {
          fastName = 'Неделен Пост (Среда/Петок)';
          fastType = FastType.fishFast;
        }
      }
    }

    if (monastic != null) (fastType, fastName) = _typikonFast(monastic);

    // The Julian date, by the calendar rule rather than a fixed 13 days:
    // the gap widens to 14 on 1 March 2100.
    final (julianYear, julianMonth, julianDay) = gregorianToJulian(
      date.year,
      date.month,
      date.day,
    );
    final julianDate = DateTime(julianYear, julianMonth, julianDay);
    final julianFormatted =
        '${DateFormat('d MMMM', 'mk').format(julianDate)} (Стар стил)';

    final month = date.month;
    final day = date.day;
    final feastName = _getFeastName(month, day, date, easter);

    return DailyCalendarState(
      churchDate: julianFormatted,
      fastType: fastType,
      fastName: fastName,
      feastName: feastName,
    );
  }

  /// The fast by the Typikon, as the lectionary records it: dry eating on the
  /// weekdays of the fasts and on every Wednesday and Friday, oil only where
  /// a feast or the weekday gives it. The lectionary's exception field also
  /// lists what a feast would relax on days that are no fast at all, so the
  /// fast level decides first whether there is a fast.
  static (FastType, String) _typikonFast(OrthocalDay day) {
    const none = (FastType.noFast, 'Мрсен ден');
    final exception = day.fastException ?? 0;
    if (exception == 11) return none; // a fast-free week
    if (exception == 7) return (FastType.dairyFast, 'Сирна седмица');
    final level = day.fastLevel ?? 0;
    if (level == 0) return none;

    final type = switch (exception) {
      1 || 3 || 6 || 8 => FastType.oilFast,
      2 || 4 => FastType.fishFast,
      _ => FastType.strictFast, // 0 dry eating, 5 wine only, 9 and 10 strict
    };
    final name = switch (level) {
      2 => 'Велигденски Пост (Велик Пост)',
      3 => 'Петровденски Пост (Апостолски)',
      4 => 'Богородичен Пост',
      5 => 'Божиќен Пост (Филипов)',
      _ when exception == 8 || exception == 9 => 'Еднодневен пост',
      _ => 'Неделен Пост (Среда/Петок)',
    };
    return (type, name);
  }

  // Check if the current date is in a compact "free" week where fasting on Wed/Fri is relaxed
  static bool _isCompactWeek(DateTime date, DateTime easter) {
    // 1. From Божиќ to Водокрст, 7 to 17 January, as the MPC keeps it.
    if (date.month == 1 && date.day >= 7 && date.day <= 17) return true;

    // 2. Publican and Pharisee Week (10 weeks before Easter)
    final phariseeStart = addDays(easter, -70);
    final phariseeEnd = addDays(easter, -64);
    if (_isSameOrAfter(date, phariseeStart) && !date.isAfter(phariseeEnd)) {
      return true;
    }

    // 3. Cheesefare Week (week before Great Lent) - no meat, but dairy is allowed, handled separately

    // 4. Bright Week (Easter Sunday to next Saturday)
    final brightStart = easter;
    final brightEnd = addDays(easter, 6);
    if (_isSameOrAfter(date, brightStart) && !date.isAfter(brightEnd)) {
      return true;
    }

    // 5. Pentecost Week (Pentecost Sunday to next Saturday)
    final pentecostStart = addDays(easter, 49);
    final pentecostEnd = addDays(easter, 55);
    if (_isSameOrAfter(date, pentecostStart) && !date.isAfter(pentecostEnd)) {
      return true;
    }

    return false;
  }

  // Saints and major feasts database
  static String? _getFeastName(
    int month,
    int day,
    DateTime date,
    DateTime easter,
  ) {
    // Movable Feasts check
    if (_isSameDay(date, easter)) {
      return 'СВЕТЛО ВОСКРЕСЕНИЕ ХРИСТОВО (ВЕЛИГДЕН)';
    }
    if (_isSameDay(date, addDays(easter, -7))) {
      return 'Влегување на Господ Исус Христос во Ерусалим (Цветници)';
    }
    if (_isSameDay(date, addDays(easter, -8))) {
      return 'Лазарева сабота';
    }
    // The Triodion Sundays the lectionary names only by number, or not at
    // all: its feast list for the first of them reads "Beginning of the
    // Lenten Triodion", which stays as a second line.
    if (_isSameDay(date, addDays(easter, -70))) {
      return 'Недела на митарот и фарисејот';
    }
    if (_isSameDay(date, addDays(easter, -63))) {
      return 'Недела на блудниот син';
    }
    if (_isSameDay(date, addDays(easter, -35))) {
      return 'Втора недела од Великиот пост — Свети Григориј Палама';
    }
    if (_isSameDay(date, addDays(easter, -21))) {
      return 'Четврта недела од Великиот пост — Свети Јован Лествичник';
    }
    if (_isSameDay(date, addDays(easter, -14))) {
      return 'Петта недела од Великиот пост — Преподобна Марија Египетска';
    }
    if (_isSameDay(date, addDays(easter, -3))) {
      return 'Велики Четврток (Тајна вечера)';
    }
    if (_isSameDay(date, addDays(easter, -1))) {
      return 'Велика Сабота (Слегување во адот)';
    }
    if (_isSameDay(date, addDays(easter, 1))) {
      return 'Воскресение Христово (втор ден)';
    }
    if (_isSameDay(date, addDays(easter, 2))) {
      return 'Воскресение Христово (трет ден)';
    }
    // The lectionary lists the Life-giving Spring among Bright Friday's
    // saints, and the MPC prints "Источен петок – Балаклија" in red.
    if (_isSameDay(date, addDays(easter, 5))) {
      return 'Источен петок — Балаклија (Живоносен источник)';
    }
    if (_isSameDay(date, addDays(easter, -2))) {
      return 'Велики Петок (Распетие Христово)';
    }
    if (_isSameDay(date, addDays(easter, 39))) {
      return 'Вознесение Христово (Спасовден)';
    }
    if (_isSameDay(date, addDays(easter, 49))) {
      return 'Слегување на Светиот Дух (Духови / Педесетница)';
    }

    // The synaxis of all Macedonian saints is kept on the first Sunday of
    // October, by the civil calendar.
    if (date.month == 10 && date.day <= 7 && date.weekday == DateTime.sunday) {
      return 'Собор на сите македонски Светители';
    }

    // Fixed Feasts
    return _fixedFeast(month, day);
  }

  /// The Macedonian name of a fixed feast, or null on an ordinary day.
  ///
  /// This used to return a hand-written list of the day's saints alongside the
  /// name. Nothing ever rendered it -- the calendar screen shows the
  /// commemorations resolved for the day, not these -- and its `default`
  /// branches repeated the same three names for every unnamed day of a month,
  /// so it was removed rather than wired up.
  static String? _fixedFeast(int month, int day) {
    switch (month) {
      case 1:
        switch (day) {
          case 5:
            return 'Свети Наум Охридски'; // 23 December old style
          case 7:
            return 'РОЖДЕСТВО ХРИСТОВО (БОЖИЌ)';
          case 8:
            return 'Собор на Пресвета Богородица';
          case 9:
            return 'Свети Првомаченик и Архиѓакон Стефан';
          case 14:
            return 'Обрезание Господово / Св. Василиј Велики (Василица)';
          case 18:
            return 'Водокрст (Крстовден пред Богојавление)';
          case 19:
            return 'БОГОЈАВЛЕНИЕ (ВОДИЦИ)';
          case 20:
            return 'Собор на Свети Јован Крстител';
          case 27:
            return 'Свети Сава, прв архиепископ Српски';
          case 28:
            return 'Преподобен Гаврил Лесновски'; // 15 January old style
          default:
            return null;
        }
      case 2:
        switch (day) {
          case 12:
            return 'Светите Тројца Светители';
          case 14:
            return 'Свети маченик Трифун';
          case 15:
            return 'Сретение Господово';
          case 24:
            return 'Светиот маченик Георгиј Кратовски'; // 11 February old style
          case 27:
            return 'Упокоение на Свети Кирил Солунски'; // 14 February old style
          default:
            return null;
        }
      case 4:
        switch (day) {
          case 7:
            return 'БЛАГОВЕШТЕНИЕ (БЛАГОВЕЦ)';
          default:
            return null;
        }
      case 5:
        switch (day) {
          case 6:
            return 'Свети Великомаченик Георгиј (Ѓурѓовден)';
          case 22:
            // 9 May old style (Никола летен); the MPC lists Prophet Isaiah first.
            return 'Пренос на моштите на Свети Николај, Чудотворец Мирликиски (Свети Никола летен)';
          case 24:
            return 'Светите Кирил и Методиј (Ден на сесловенските просветители)';
          case 27:
            // 14 May old style; the MPC prints him in red.
            return 'Свети Леонтиј Струмички, патријарх Ерусалимски';
          default:
            return null;
        }
      case 6:
        switch (day) {
          case 3:
            return 'Светите Цар Константин и Царица Елена';
          default:
            return null;
        }
      case 7:
        switch (day) {
          case 3:
            return 'Преподобен Наум Охридски Чудотворец'; // 20 June old style
          case 7:
            return 'Раѓање на Свети Јован Крстител (Иванден)';
          case 12:
            return 'СВЕТИТЕ АПОСТОЛИ ПЕТАР И ПАВЛЕ (ПЕТРОВДЕН)';
          case 13:
            return 'Собор на Светите Дванаесет Апостоли (Павловден)';
          default:
            return null;
        }
      case 8:
        switch (day) {
          case 2:
            return 'Свети Пророк Илија (Илинден)';
          case 9:
            return 'Свети Климент Охридски и Свети Седмочисленици';
          case 19:
            return 'ПРЕОБРАЖЕНИЕ НА ГОСПОД ИСУС ХРИСТОС';
          case 29:
            return 'Преподобен Јоаким Осоговски'; // 16 August old style
          case 28:
            return 'УСПЕНИЕ НА ПРЕСВЕТА БОГОРОДИЦА (ГОЛЕМА БОГОРОДИЦА)';
          default:
            return null;
        }
      case 9:
        switch (day) {
          case 11:
            // St Spaso of Radovish was martyred on 29 August 1794, and the
            // MPC keeps him on this day under his own name; 8 August old
            // style is only the Prologue's joint entry with Triandafil.
            return 'Отсекување на главата на Свети Јован Крстител / '
                'Светиот маченик Анастасиј (Спасо) Радовишки';
          case 21:
            return 'РОЖДЕСТВО НА ПРЕСВЕТА БОГОРОДИЦА (МАЛА БОГОРОДИЦА)';
          case 27:
            return 'Воздвижение на Чесниот Крст (Крстовден)';
          default:
            return null;
        }
      case 10:
        switch (day) {
          case 26:
            return 'Светата великомаченичка Злата Мегленска'; // 13 October old style
          case 27:
            return 'Преподобна Параскева (Света Петка) Епиватска';
          case 31:
            return 'Свети Апостол Лука / Свети Петар Цетињски';
          default:
            return null;
        }
      case 11:
        switch (day) {
          case 1:
            return 'Преподобен Прохор Пчински'; // 19 October old style
          case 8:
            return 'Свети Великомаченик Димитриј (Митровден)';
          case 16:
            // 3 November old style (Ѓурѓиц); the MPC lists St Acepsimas first.
            return 'Светиот великомаченик Георгиј – Ѓурѓиц';
          case 21:
            return 'Собор на Свети Архангел Михаил (Аранѓеловден)';
          default:
            return null;
        }
      case 12:
        switch (day) {
          case 4:
            return 'Воведение на Пресвета Богородица (Пречиста)';
          case 8:
            return 'Свети Климент Охридски Чудотворец';
          case 9:
            // 26 November old style, the dedication of St George's church in
            // Kyiv: kept as the day's feast, ahead of the saints the MPC
            // lists for it.
            return 'Свети Великомаченик Георгиј';
          case 11:
            // 28 November old style, kept in Strumica; the MPC prints it in
            // red, after four saints it lists first.
            return 'Светите Петнаесет Тиверополски свештеномаченици';
          case 19:
            return 'Свети Николај Мирликиски Чудотворец (Свети Никола)';
          default:
            return null;
        }
      default:
        return null;
    }
  }

  /// [date] moved by [days] calendar days, at midnight. Not `date.add(Duration
  /// (days: n))`: that adds 24-hour days, and across the change to or from
  /// summer time it lands at 23:00 the day before. In Macedonia that made
  /// Forgiveness Sunday the first day of Lent, put the old-style date a day out
  /// for two weeks after each change, and left "next day" stuck on 25 October.
  static DateTime addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _isSameOrAfter(DateTime date, DateTime other) =>
      !date.isBefore(DateTime(other.year, other.month, other.day));

  static bool _isDateInRange(DateTime date, DateTime start, DateTime end) =>
      _isSameOrAfter(date, start) &&
      !date.isAfter(DateTime(end.year, end.month, end.day));
}
