import 'dart:math' as math;

import '../../models/orthocal.dart';
import 'calendar_math.dart';
import 'lectionary_bundle.dart';
import 'liturgical_year.dart';

abstract final class FastLevels {
  static const noFast = 0;
  static const fast = 1;
  static const lentenFast = 2;
  static const apostlesFast = 3;
  static const dormitionFast = 4;
  static const nativityFast = 5;
}

const List<String> fastLevelDescs = [
  'No Fast',
  'Fast',
  'Lenten Fast',
  'Apostles Fast',
  'Dormition Fast',
  'Nativity Fast',
];

const List<String> fastExceptionsDescs = [
  '',
  'Wine and Oil are Allowed',
  'Fish, Wine and Oil are Allowed',
  'Wine and Oil are Allowed',
  'Fish, Wine and Oil are Allowed',
  'Wine is Allowed',
  'Wine, Oil and Caviar are Allowed',
  'Meat Fast',
  'Strict Fast (Wine and Oil)',
  'Strict Fast',
  'No overrides',
  'Fast Free',
];

const Map<int, String> feastLevelsDescs = {
  -1: 'No Liturgy',
  0: 'Liturgy',
  1: 'Presanctified',
  2: 'Black squigg (6-stich typikon symbol)',
  3: 'Red squigg (doxology typikon symbol)',
  4: 'Red cross (polyeleos typikon symbol)',
  5: 'Red cross half-circle (vigil typikon symbol)',
  6: 'Red cross circle (great feast typikon symbol)',
  7: 'Major feast Theotokos',
  8: 'Major feast Lord',
};

/// One liturgical day in the Slavic tradition on the Julian calendar.
/// Offline port of orthocal-python `Day`/`SlavicDay` (MIT).
class SlavicDay {
  SlavicDay._(this.data, int civilYear, int civilMonth, int civilDay) {
    jdn = gregorianToJdn(civilYear, civilMonth, civilDay);
    final (jy, jm, jd) = jdnToJulian(jdn);
    year = jy;
    month = jm;
    day = jd;
    gregorianMonth = civilMonth;
    gregorianDay = civilDay;
    final (pdistValue, pyearValue) = computeJulianPaschaDistance(
      year,
      month,
      day,
    );
    pdist = pdistValue;
    pyear = pyearValue;
    weekday = weekdayFromPdist(pdist);
    _collectDays();
    _applyFastingAdjustments();
  }

  static SlavicDay createSync(
    LectionaryData data,
    int year,
    int month,
    int day,
  ) => SlavicDay._(data, year, month, day);
  final LectionaryData data;

  late final int jdn;
  late final int year; // church (Julian) year
  late final int month; // church month
  late final int day; // church day
  late final int gregorianMonth;
  late final int gregorianDay;
  late final int pdist;
  late final int pyear;
  late final int weekday;

  SlavicYear get _yr => _yearCache.putIfAbsent(pyear, () => SlavicYear(pyear));
  static final Map<int, SlavicYear> _yearCache = {};

  late final List<DayRow> days;
  late List<String> titles;
  late final List<String> feasts;
  late List<String> serviceNotes;
  late final int feastLevel;
  late int fastLevel;
  late int fastException;
  late List<String> saints;
  late List<String> minimalSaints;

  void _collectDays() {
    // Upstream's `Day.objects.filter(q)` carries no ORDER BY, so the rows come
    // back in OR-term order -- paschal, then float, then fixed -- which is the
    // order titles/feasts/service_notes are joined in. Keep that order here.
    // The commemoration query below re-sorts by day id instead.
    final candidates = <DayRow>[
      ...data.paschalDays(pdist),
      if (_yr.floats[pdist] != null) ...data.paschalDays(_yr.floats[pdist]!),
      ...data.fixedDays(month, day),
    ];
    days = _preferTraditionDays(candidates.where((d) => !d.isGreek).toList());

    titles = [
      for (final d in days)
        if (d.fullTitle.isNotEmpty) d.fullTitle,
    ];
    feasts = [
      for (final d in days)
        if (d.feastName.isNotEmpty) d.feastName,
    ];
    serviceNotes = [
      for (final d in days)
        if (d.serviceNote.isNotEmpty) d.serviceNote,
    ];
    feastLevel = days.map((d) => d.feastLevel).reduce(math.max);
    fastLevel = days.map((d) => d.fast).reduce(math.max);
    fastException = days.map((d) => d.fastException).reduce(math.max);

    _collectCommemorations(candidates);
  }

  /// Port of upstream `_add_supplemental_commemorations` (Julian mode).
  void _collectCommemorations(List<DayRow> candidates) {
    // Upstream orders this query by ('day_id', 'ordering'), so walk the day
    // rows by id rather than in the OR-term order `candidates` arrives in.
    // Each per-day list is already sorted by ordering at parse time.
    final byRowId = [...candidates]..sort((a, b) => a.rowId.compareTo(b.rowId));
    final comms = <CommemorationRow>[
      for (final day in byRowId) ...?data.commsByDayRowId[day.rowId],
    ]..removeWhere((c) => c.tradition == 2 || c.newStyle);
    // Julian mode: new-style commemorations re-key on the civil date and are
    // always additive.
    final civilKey = gregorianMonth * 100 + gregorianDay;
    final newStyle = data.newStyleByCivil[civilKey] ?? const [];

    final winningIds = {for (final d in days) d.rowId};
    final grouped = <int, List<CommemorationRow>>{};
    final additive = <CommemorationRow>[];
    for (final dc in comms) {
      if (dc.dayNative && dc.ordering >= 0) {
        grouped.putIfAbsent(dc.dayRowId, () => []).add(dc);
      } else if (!dc.dayNative && dc.ordering >= 0) {
        additive.add(dc);
      } else if (!winningIds.contains(dc.dayRowId)) {
        additive.add(dc);
      }
    }

    saints = [
      for (final list in grouped.values)
        for (final dc in list) dc.title,
      for (final dc in additive) dc.title,
      for (final dc in newStyle) dc.title,
    ];
    minimalSaints = saints.take(3).toList();
  }

  void _applyFastingAdjustments() {
    if (fastException == 11) {
      fastLevel = FastLevels.noFast;
      return;
    }

    if (pdist > 56 && pdist < _yr.peterAndPaul) {
      fastLevel = FastLevels.apostlesFast;
      if (pdist == 57) serviceNotes.add("Beginning of Apostles' Fast");
    }

    switch (fastLevel) {
      case FastLevels.lentenFast:
        if (fastException == 2) fastException -= 1;
      case FastLevels.dormitionFast:
        if (feastLevel < 7 && fastException > 0) fastException = 0;
        if ((weekday == Weekday.sunday || weekday == Weekday.saturday) &&
            fastException == 0) {
          fastException += 1;
        }
      case FastLevels.apostlesFast || FastLevels.nativityFast:
        switch (weekday) {
          case Weekday.tuesday || Weekday.thursday:
            if (fastException == 0) fastException += 1;
          case Weekday.wednesday || Weekday.friday:
            if (feastLevel < 4 && fastException > 1) fastException = 1;
          case Weekday.sunday || Weekday.saturday:
            fastException = 2;
        }
        if (_yr.nativity - 6 < pdist &&
            pdist < _yr.nativity - 1 &&
            fastException > 1) {
          fastException = 1;
        }
    }

    if ((pdist == _yr.nativity - 1 || pdist == _yr.theophany - 1) &&
        (weekday == Weekday.sunday || weekday == Weekday.saturday)) {
      fastException = 1;
    }
  }

  bool get hasNoMemorial =>
      (pdist == -36 || pdist == -29 || pdist == -22) &&
      month == 3 &&
      (day == 9 || day == 24 || day == 25 || day == 26);

  bool get hasMatinsGospel {
    if (weekday != Weekday.sunday) return true;
    if (pdist > -8 && pdist < 50) return false;
    if (feastLevel < 7) return false;
    return true;
  }

  int get precedingPdist => pdist >= 0 ? pdist : jdn - _yr.previousPascha;

  int get tone {
    // Bright Week shows no tone. Every other day carries the tone of the
    // cycle, Lazarus Saturday and Holy Week included, as the printed
    // Macedonian calendar for 2026 gives it.
    if (pdist >= 0 && pdist < 7) return 0;
    final nthSunday = precedingPdist ~/ 7;
    return (nthSunday - 1) % 8 + 1;
  }

  /// The week after Pentecost as the MPC prints it: a week runs from its
  /// Sunday to the Saturday after, and the weekdays keep that Sunday's number
  /// and tone. "22 седмица по Педесетница; глас 5" covers 1 to 7 November
  /// 2026, and 8 November begins "23 седмица; глас 6". The Russian calendars
  /// call the Monday after the Nth Sunday week N+1, which put "Седмица 23"
  /// beside the 22nd week's tone. Pentecost week is the 1st, as is the week
  /// of All Saints, the 1st Sunday. The count runs on through Nativity and
  /// stops where the Triodion takes over the names, at the Publican and
  /// Pharisee.
  int? get pentecostWeek {
    if (pdist >= -70 && pdist <= 49) return null;
    final week = (precedingPdist - 49) ~/ 7;
    return week < 1 ? 1 : week;
  }

  int? get eothinonGospel {
    if (weekday != Weekday.sunday) return null;
    if (pdist > -8 && pdist < 50) return null;
    if (feastLevel >= 7) return null;
    final nthSunday = (precedingPdist - 49) ~/ 7;
    return (nthSunday - 1) % 11 + 1;
  }

  bool get hasNoParemias => _yr.hasNoParemias(pdist);
  bool get hasMovedParemias => _yr.hasMovedParemias(pdist);

  bool get hasDailyReadings => _yr.hasDailyReadings(pdist);

  int? get epistlePdist {
    if (!hasDailyReadings) return null;
    if (pdist == 49 + 29 * 7) return _yr.forefathers;
    if (pdist >= 49 + 32 * 7) return jdn - _yr.nextPascha;
    return pdist;
  }

  int? get gospelPdist {
    if (!hasDailyReadings) return null;
    // Luke 14:16-24, the Gospel of the 28th Sunday, belongs to the Sunday of
    // the Forefathers. On a 28th Sunday that is not that Sunday the MPC reads
    // the 31st Sunday's, Luke 18:35-43, as its calendar did on 29 Dec 2019 and
    // 13 Dec 2026.
    if (weekday == Weekday.sunday &&
        pdist == 49 + 28 * 7 &&
        pdist != _yr.forefathers) {
      return 49 + 31 * 7;
    }
    if (weekday == Weekday.sunday &&
        pdist > _yr.sunAfterTheophany &&
        _yr.extraSundays > 1) {
      final i = (pdist - _yr.sunAfterTheophany) ~/ 7;
      final reserves = _yr.reserves;
      if (i - 1 >= 0 && i - 1 < reserves.length) return reserves[i - 1];
    }
    if (pdist > _yr.satBeforeTheophany) return jdn - _yr.nextPascha;
    if (pdist > _yr.lukanJumpThreshold) return pdist + _yr.lukanJump;
    return pdist;
  }

  List<OrthocalReading> getReadings() {
    final candidates = <ReadingRow>[];
    void addAll(List<ReadingRow> rows, bool Function(ReadingRow) keep) {
      for (final row in rows) {
        if (keep(row)) candidates.add(row);
      }
    }

    addAll(
      data.paschalReadings(pdist),
      (r) => r.source != 'Gospel' && r.source != 'Epistle',
    );

    final gospelPdistValue = gospelPdist;
    if (gospelPdistValue != null) {
      addAll(
        data.paschalReadings(gospelPdistValue),
        (r) => r.source == 'Gospel' && !(hasNoMemorial && r.desc == 'Departed'),
      );
    }

    final epistlePdistValue = epistlePdist;
    if (epistlePdistValue != null) {
      addAll(
        data.paschalReadings(epistlePdistValue),
        (r) =>
            r.source == 'Epistle' && !(hasNoMemorial && r.desc == 'Departed'),
      );
    }

    final floatIndex = _yr.floats[pdist];
    if (floatIndex != null) {
      addAll(data.paschalReadings(floatIndex), (_) => true);
    }

    final eothinon = eothinonGospel;
    if (eothinon != null && eothinon > 0) {
      addAll(data.paschalReadings(eothinon + 700), (_) => true);
    }

    if (hasMovedParemias) {
      // Paremias moved to the previous day's vespers come from the
      // following calendar day.
      final next = jdnToJulian(jdn + 1);
      addAll(
        data.fixedReadings(next.$2, next.$3),
        (r) => r.source == 'Vespers',
      );
    }

    final skipTheotokos =
        month == 3 &&
        day == 26 &&
        (weekday == Weekday.monday ||
            weekday == Weekday.tuesday ||
            weekday == Weekday.thursday);
    addAll(data.fixedReadings(month, day), (r) {
      if (!hasMatinsGospel && r.source == 'Matins Gospel') return false;
      if (hasNoParemias && r.source == 'Vespers') return false;
      if (skipTheotokos && r.desc == 'Theotokos') return false;
      return true;
    });

    final rows = preferTradition(_sortByOrdering(candidates));

    final readings = <OrthocalReading>[];
    for (final row in rows) {
      final pericope = data.pericopes[row.pericopeIndex];
      final reading = OrthocalReading(
        source: row.source,
        book: pericope.book,
        description: row.desc.isEmpty ? null : row.desc,
        display: pericope.display,
        shortDisplay: pericope.shortDisplay,
      );
      if (-42 < pdist &&
          pdist < -7 &&
          feastLevel < 7 &&
          row.source == 'Matins Gospel') {
        readings.insert(0, reading);
      } else {
        readings.add(reading);
      }
    }
    return readings;
  }

  /// Mirrors the API's abbreviated_reading_indices.
  List<int> abbreviatedReadingIndices(List<OrthocalReading> readings) {
    final candidates = <ReadingRow>[];

    void addAll(List<ReadingRow> rows, bool Function(ReadingRow) keep) {
      for (final row in rows) {
        if (keep(row)) candidates.add(row);
      }
    }

    addAll(
      data.paschalReadings(pdist),
      (r) => r.source != 'Gospel' && r.source != 'Epistle',
    );

    final gospelPdistValue = gospelPdist;
    if (gospelPdistValue != null) {
      addAll(
        data.paschalReadings(gospelPdistValue),
        (r) => r.source == 'Gospel' && !(hasNoMemorial && r.desc == 'Departed'),
      );
    }

    final epistlePdistValue = epistlePdist;
    if (epistlePdistValue != null) {
      addAll(
        data.paschalReadings(epistlePdistValue),
        (r) =>
            r.source == 'Epistle' && !(hasNoMemorial && r.desc == 'Departed'),
      );
    }

    if (feastLevel >= 2 && fastException != 10) {
      final skipTheotokos =
          month == 3 &&
          day == 26 &&
          (weekday == Weekday.monday ||
              weekday == Weekday.tuesday ||
              weekday == Weekday.thursday);
      addAll(data.fixedReadings(month, day), (r) {
        if (r.source != 'Epistle' && r.source != 'Gospel') return false;
        if (skipTheotokos && r.desc == 'Theotokos') return false;
        return true;
      });
    }

    final floatIndex = _yr.floats[pdist];
    if (floatIndex != null) {
      addAll(
        data.paschalReadings(floatIndex),
        (r) => r.source == 'Epistle' || r.source == 'Gospel',
      );
    }

    final rows = preferTradition(_sortByOrdering(candidates));

    if (rows.isEmpty) return const [];

    OrthocalReading toReading(ReadingRow row) {
      final pericope = data.pericopes[row.pericopeIndex];
      return OrthocalReading(
        source: row.source,
        book: pericope.book,
        description: row.desc.isEmpty ? null : row.desc,
        display: pericope.display,
        shortDisplay: pericope.shortDisplay,
      );
    }

    var abridged = rows.map(toReading).toList();
    final sources = rows.map((r) => r.source).toList();
    if (sources.contains('Epistle') && sources.contains('Gospel')) {
      final epistleIdx = sources.indexOf('Epistle');
      var gospelIdx = -1;
      for (var i = epistleIdx; i < sources.length; i++) {
        if (sources[i] == 'Gospel') {
          gospelIdx = i;
          break;
        }
      }
      if (gospelIdx < 0) gospelIdx = sources.indexOf('Gospel');
      abridged = [abridged[epistleIdx], abridged[gospelIdx]];
    }

    final displays = readings.map((r) => r.display).toList();
    return [
      for (final reading in abridged) displays.indexOf(reading.display),
    ].where((i) => i >= 0).toList();
  }

  /// Stable sort by `ordering`, ties broken by the order the rows were
  /// collected.
  ///
  /// Upstream runs one `Reading.objects.filter(q).order_by('ordering')` where
  /// `q` is a chain of OR'd terms. SQLite resolves that with a multi-index OR
  /// scan that emits rows term by term, in the order the terms were OR'd
  /// together, and its merge sorter then keeps equal `ordering` values in that
  /// order. Collecting candidates in the same term order and breaking ties on
  /// the collection index reproduces it exactly -- including Gospel landing
  /// before Epistle when both carry the same ordering, because the gospel term
  /// is OR'd in first.
  static List<ReadingRow> _sortByOrdering(List<ReadingRow> candidates) {
    final indexed = [
      for (var i = 0; i < candidates.length; i++) (i, candidates[i]),
    ]..sort((a, b) {
      final byOrdering = a.$2.ordering.compareTo(b.$2.ordering);
      return byOrdering != 0 ? byOrdering : a.$1.compareTo(b.$1);
    });
    return [for (final entry in indexed) entry.$2];
  }

  List<T> _preferTraditionDays<T extends DayRow>(List<T> rows) {
    final kept = <T>[];
    final slotIndex = <String, int>{};
    for (final row in rows) {
      final slot = '${row.pdist}:${row.month}:${row.day}';
      final existing = slotIndex[slot];
      if (existing != null) {
        if (row.tradition == 1) kept[existing] = row;
      } else {
        slotIndex[slot] = kept.length;
        kept.add(row);
      }
    }
    return kept;
  }

  List<ReadingRow> preferTradition(List<ReadingRow> rows) {
    final kept = <ReadingRow>[];
    final slotIndex = <String, int>{};
    for (final row in rows) {
      final slot =
          '${row.pdist}:${row.month}:${row.day}:${row.source}:${row.ordering}:${row.desc}';
      final existing = slotIndex[slot];
      if (existing != null) {
        if (row.traditionSlavic) kept[existing] = row;
      } else {
        slotIndex[slot] = kept.length;
        kept.add(row);
      }
    }
    return kept;
  }

  String get summaryTitle {
    if (weekday == 0 || (pdist > -9 && pdist < 7)) {
      if (titles.isNotEmpty) return titles.join('; ');
    }
    if (feasts.isNotEmpty) return feasts.join('; ');
    if (minimalSaints.isNotEmpty) return minimalSaints.join('; ');
    if (titles.isNotEmpty) return titles.join('; ');
    return '';
  }

  OrthocalDay toOrthocalDay() {
    final readings = getReadings();
    final abbreviatedIndices = abbreviatedReadingIndices(readings);
    return OrthocalDay(
      year: year,
      month: month,
      day: day,
      weekday: weekday,
      tone: tone,
      pentecostWeek: pentecostWeek,
      titles: titles.isEmpty ? null : titles,
      feasts: feasts.isEmpty ? null : feasts,
      summaryTitle: summaryTitle,
      feastLevel: feastLevel,
      feastLevelDescription: feastLevelsDescs[feastLevel] ?? 'Liturgy',
      fastLevel: fastLevel,
      fastLevelDesc: fastLevelDescs[fastLevel],
      fastException: fastException,
      fastExceptionDesc: fastExceptionsDescs[fastException],
      saints: saints.isEmpty ? null : saints,
      readings: readings,
      abbreviatedReadingIndices:
          abbreviatedIndices.isEmpty ? null : abbreviatedIndices,
    );
  }
}
