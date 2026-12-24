import 'calendar_math.dart';

/// Floating-feast indices into the lectionary data.
/// Mirrors orthocal-python `FloatIndex`.
abstract final class FloatIndex {
  static const fathersSix = 1001;
  static const fathersSeventh = 1002;
  static const demetriusSaturday = 1003;
  static const synaxisUnmercenaries = 1004;
  static const satBeforeElevationMoved = 1005;
  static const satBeforeElevation = 1006;
  static const sunBeforeElevation = 1007;
  static const satAfterElevation = 1008;
  static const sunAfterElevation = 1009;
  static const sunForefathers = 1010;
  static const satBeforeNativity = 1011;
  static const sunBeforeNativity = 1012;
  static const royalHoursNativityFriday = 1013;
  static const eveNativity = 1014;
  static const satBeforeNativityEve = 1015;
  static const sunBeforeNativityEve = 1016;
  static const satAfterNativityBeforeTheophany = 1017;
  static const satAfterNativityFriday = 1018;
  static const satAfterNativity = 1019;
  static const sunAfterNativityMonday = 1020;
  static const sunAfterNativitiy = 1021;
  static const satBeforeTheophany = 1022;
  static const satBeforeTheophanyJan = 1023;
  static const sunBeforeTheophany = 1024;
  static const royalHoursTheophanyFriday = 1025;
  static const theophanyEve = 1026;
  static const satBeforeTheophanyEve = 1027;
  static const sunBeforeTheophanyEve = 1028;
  static const satAfterTheophany = 1029;
  static const sunAfterTheophany = 1030;
  static const newMartyrsRussia = 1031;
  static const annunciationParemFriday = 1032;
  static const annunciationSat = 1033;
  static const annunciationSun = 1034;
  static const annunciationMon = 1035;
  static const annunciationParemEve = 1036;
  static const annunciationWeekday = 1037;
  static const leavetakingTheophanyWeekday = 1038;
}

abstract final class Weekday {
  static const sunday = 0;
  static const monday = 1;
  static const tuesday = 2;
  static const wednesday = 3;
  static const thursday = 4;
  static const friday = 5;
  static const saturday = 6;
}

/// Slavic liturgical year anchored on Pascha.
/// Ported from orthocal-python `ByzantineYear`/`SlavicYear` in Julian mode.
class SlavicYear {
  SlavicYear(this.year) {
    pascha = computePaschaJdn(year);
    final (
      satBeforeElevationValue,
      sunBeforeElevationValue,
      satAfterElevationValue,
      sunAfterElevationValue,
    ) = surroundingWeekends(elevation);
    satBeforeElevation = satBeforeElevationValue;
    sunBeforeElevation = sunBeforeElevationValue;
    satAfterElevation = satAfterElevationValue;
    sunAfterElevation = sunAfterElevationValue;

    final (
      satBeforeTheophanyValue,
      sunBeforeTheophanyValue,
      satAfterTheophanyValue,
      sunAfterTheophanyValue,
    ) = surroundingWeekends(theophany);
    satBeforeTheophany = satBeforeTheophanyValue;
    sunBeforeTheophany = sunBeforeTheophanyValue;
    satAfterTheophany = satAfterTheophanyValue;
    sunAfterTheophany = sunAfterTheophanyValue;

    final (
      satBeforeNativityValue,
      sunBeforeNativityValue,
      satAfterNativityValue,
      sunAfterNativityValue,
    ) = surroundingWeekends(nativity);
    satBeforeNativity = satBeforeNativityValue;
    sunBeforeNativity = sunBeforeNativityValue;
    satAfterNativity = satAfterNativityValue;
    sunAfterNatity = sunAfterNativityValue;
  }

  final int year;
  late final int pascha;

  late final int satBeforeElevation;
  late final int sunBeforeElevation;
  late final int satAfterElevation;
  late final int sunAfterElevation;

  late final int satBeforeTheophany;
  late final int sunBeforeTheophany;
  late final int satAfterTheophany;
  late final int sunAfterTheophany;

  late final int satBeforeNativity;
  late final int sunBeforeNativity;
  late final int satAfterNativity;
  late final int sunAfterNatity;

  int get previousPascha => computePaschaJdn(year - 1);
  int get nextPascha => computePaschaJdn(year + 1);

  int dateToPdist(int month, int day, int ofYear) =>
      julianToJdn(ofYear, month, day) - pascha;

  int get theophany => dateToPdist(1, 6, year + 1);
  int get finding => dateToPdist(2, 24, year);
  int get annunciation => dateToPdist(3, 25, year);
  int get peterAndPaul => dateToPdist(6, 29, year);
  int get beheading => dateToPdist(8, 29, year);
  int get nativityTheotokos => dateToPdist(9, 8, year);
  int get elevation => dateToPdist(9, 14, year);
  int get nativity => dateToPdist(12, 25, year);

  int get fathersSix {
    final pdist = dateToPdist(7, 16, year);
    final weekday = weekdayFromPdist(pdist);
    if (weekday < Weekday.thursday) return pdist - weekday;
    return pdist + 7 - weekday;
  }

  int get fathersSeventh {
    var pdist = dateToPdist(10, 11, year);
    final weekday = weekdayFromPdist(pdist);
    if (weekday > Weekday.sunday) pdist += 7 - weekday;
    return pdist;
  }

  int get demetriusSaturday {
    final pdist = dateToPdist(10, 26, year);
    return pdist - weekdayFromPdist(pdist) - 1;
  }

  int get synaxisUnmercenaries {
    final pdist = dateToPdist(11, 1, year);
    return pdist + 7 - weekdayFromPdist(pdist);
  }

  int get forefathers {
    final weekday = weekdayFromPdist(nativity);
    return nativity - 14 + ((7 - weekday) % 7);
  }

  int get newMartyrsRussia {
    final pdist = dateToPdist(1, 25, year + 1);
    final weekday = weekdayFromPdist(pdist);
    if (weekday < Weekday.thursday) return pdist - weekday;
    return pdist - weekday + 7;
  }

  /// How far the Gospel of Luke is moved to begin after the Sunday after the
  /// Elevation, as the OCA and the Greeks read it. The MPC does not move it:
  /// it reads each Sunday after Pentecost by its number, Luke 5:1-11 on the
  /// eighteenth wherever that falls, as its calendar showed in 2016-2026
  /// (Luke 5:1-11 on 27 Oct 2024, 12 Oct 2025, 4 Oct 2026). Kept as a getter so
  /// the reserves and the Forefathers reckoning below read the same rule.
  int get lukanJump => 0;

  int get lukanJumpThreshold => sunAfterElevation;

  int get firstSunLuke => sunAfterElevation + 7;

  int get extraSundays {
    final sunBeforeZaccheus = nextPascha - 12 * 7;
    final sunAfterTheophanyJdn = pascha + sunAfterTheophany;
    return (sunBeforeZaccheus - sunAfterTheophanyJdn) ~/ 7;
  }

  /// Unread Sunday gospels saved for the Sundays between Theophany and the
  /// Triodion. Slavic-specific; empty for Greek.
  List<int> get reserves {
    final reserves = <int>[];
    final firstLuke = 49 + 7 * 18;
    final thirteenthLuke = firstLuke + 7 * 13;

    if (extraSundays != 0) {
      final forefathersTarget = forefathers + lukanJump + 7;
      for (var p = forefathersTarget; p <= thirteenthLuke; p += 7) {
        reserves.add(p);
      }
      final remainder = extraSundays - reserves.length;
      if (remainder > 0) {
        final start = firstLuke - remainder * 7;
        final end = firstLuke - 6;
        for (var p = start; p < end; p += 7) {
          reserves.add(p);
        }
      }
    }
    return reserves;
  }

  Set<int> get noDaily => {
    sunBeforeTheophany,
    sunAfterTheophany,
    theophany - 5,
    theophany - 1,
    theophany,
    forefathers,
    sunBeforeNativity,
    nativity - 1,
    nativity,
    nativity + 1,
    sunAfterNatity,
    if (satAfterTheophany == theophany + 1) satAfterTheophany,
    if (weekdayFromPdist(annunciation) == Weekday.saturday) annunciation,
  };

  bool hasDailyReadings(int pdist) => !noDaily.contains(pdist);

  bool hasMovedParemias(int pdist) => paremias[pdist] == true;
  bool hasNoParemias(int pdist) => paremias[pdist] == false;

  Map<int, bool> get paremias {
    final paremias = <int, bool>{};
    const days = [
      (2, 24),
      (2, 27),
      (3, 9),
      (3, 31),
      (4, 7),
      (4, 23),
      (4, 25),
      (4, 30),
    ];
    for (final (month, day) in days) {
      final pdist = dateToPdist(month, day, year);
      final weekday = weekdayFromPdist(pdist);
      if (-44 < pdist && pdist < -7 && weekday > Weekday.monday) {
        paremias[pdist] = false;
        paremias[pdist - 1] = true;
      }
    }
    return paremias;
  }

  Map<int, int> get floats => _floats ??= _computeFloats();
  Map<int, int>? _floats;

  Map<int, int> _computeFloats() {
    final floats = <int, int>{
      fathersSix: FloatIndex.fathersSix,
      fathersSeventh: FloatIndex.fathersSeventh,
      demetriusSaturday: FloatIndex.demetriusSaturday,
      synaxisUnmercenaries: FloatIndex.synaxisUnmercenaries,
      sunBeforeElevation: FloatIndex.sunBeforeElevation,
      satAfterElevation: FloatIndex.satAfterElevation,
      sunAfterElevation: FloatIndex.sunAfterElevation,
      forefathers: FloatIndex.sunForefathers,
      satAfterTheophany: FloatIndex.satAfterTheophany,
      sunAfterTheophany: FloatIndex.sunAfterTheophany,
      newMartyrsRussia: FloatIndex.newMartyrsRussia,
    };

    final leavetakingTheophany = theophany + 8;
    final ltWeekday = weekdayFromPdist(leavetakingTheophany);
    if (ltWeekday != Weekday.saturday && ltWeekday != Weekday.sunday) {
      floats[leavetakingTheophany] = FloatIndex.leavetakingTheophanyWeekday;
    }

    if (satBeforeElevation == nativityTheotokos) {
      floats[elevation - 1] = FloatIndex.satBeforeElevationMoved;
    } else {
      floats[satBeforeElevation] = FloatIndex.satBeforeElevation;
    }

    final nativityEve = nativity - 1;
    if (nativityEve == satBeforeNativity) {
      floats[nativity - 2] = FloatIndex.royalHoursNativityFriday;
      floats[sunBeforeNativity] = FloatIndex.sunBeforeNativity;
      floats[nativityEve] = FloatIndex.satBeforeNativityEve;
    } else if (nativityEve == sunBeforeNativity) {
      floats[nativity - 3] = FloatIndex.royalHoursNativityFriday;
      floats[satBeforeNativity] = FloatIndex.satBeforeNativity;
      floats[nativityEve] = FloatIndex.sunBeforeNativityEve;
    } else {
      floats[nativityEve] = FloatIndex.eveNativity;
      floats[satBeforeNativity] = FloatIndex.satBeforeNativity;
      floats[sunBeforeNativity] = FloatIndex.sunBeforeNativity;
    }

    switch (weekdayFromPdist(nativity)) {
      case Weekday.sunday:
        floats[satAfterNativity] = FloatIndex.satAfterNativityBeforeTheophany;
        floats[nativity + 1] = FloatIndex.sunAfterNativityMonday;
        floats[sunBeforeTheophany] = FloatIndex.sunBeforeTheophany;
        floats[theophany - 1] = FloatIndex.theophanyEve;
      case Weekday.monday:
        floats[satAfterNativity] = FloatIndex.satAfterNativityBeforeTheophany;
        floats[sunAfterNatity] = FloatIndex.sunAfterNativitiy;
        floats[theophany - 5] = FloatIndex.satBeforeTheophanyJan;
        floats[theophany - 1] = FloatIndex.theophanyEve;
      case Weekday.tuesday:
        floats[satAfterNativity] = FloatIndex.satAfterNativity;
        floats[sunAfterNatity] = FloatIndex.sunAfterNativitiy;
        floats[satBeforeTheophany] = FloatIndex.satBeforeTheophanyEve;
        floats[theophany - 5] = FloatIndex.satBeforeTheophanyJan;
        floats[theophany - 2] = FloatIndex.royalHoursTheophanyFriday;
      case Weekday.wednesday:
        floats[satAfterNativity] = FloatIndex.satAfterNativity;
        floats[sunAfterNatity] = FloatIndex.sunAfterNativitiy;
        floats[satBeforeTheophany] = FloatIndex.satBeforeTheophany;
        floats[sunBeforeTheophany] = FloatIndex.sunBeforeTheophanyEve;
        floats[theophany - 3] = FloatIndex.royalHoursTheophanyFriday;
      case Weekday.thursday || Weekday.friday:
        floats[satAfterNativity] = FloatIndex.satAfterNativity;
        floats[sunAfterNatity] = FloatIndex.sunAfterNativitiy;
        floats[satBeforeTheophany] = FloatIndex.satBeforeTheophany;
        floats[sunBeforeTheophany] = FloatIndex.sunBeforeTheophany;
        floats[theophany - 1] = FloatIndex.theophanyEve;
      case Weekday.saturday:
        floats[nativity + 6] = FloatIndex.satAfterNativityFriday;
        floats[sunAfterNatity] = FloatIndex.sunAfterNativitiy;
        floats[satBeforeTheophany] = FloatIndex.satBeforeTheophany;
        floats[sunBeforeTheophany] = FloatIndex.sunBeforeTheophany;
        floats[theophany - 1] = FloatIndex.theophanyEve;
    }

    switch (weekdayFromPdist(annunciation)) {
      case Weekday.saturday:
        floats[annunciation - 1] = FloatIndex.annunciationParemFriday;
        floats[annunciation] = FloatIndex.annunciationSat;
      case Weekday.sunday:
        floats[annunciation] = FloatIndex.annunciationSun;
      case Weekday.monday:
        floats[annunciation] = FloatIndex.annunciationMon;
      default:
        floats[annunciation - 1] = FloatIndex.annunciationParemEve;
        floats[annunciation] = FloatIndex.annunciationWeekday;
    }

    return floats;
  }
}
