import 'dart:convert';

/// Pure-Dart bundle of the Slavic lectionary extracted from orthocal-python's
/// `fixtures/calendarium.json` (MIT): pericope texts, reading rows, and day
/// rows for the `common` + `slavic` traditions.

class PericopeRow {
  const PericopeRow(this.book, this.display, this.shortDisplay);

  final String book;
  final String display;
  final String shortDisplay;
}

class ReadingRow {
  const ReadingRow({
    required this.traditionSlavic,
    required this.source,
    required this.desc,
    required this.ordering,
    required this.pdist,
    required this.month,
    required this.day,
    required this.pericopeIndex,
    required this.sequence,
  });

  final bool traditionSlavic;
  final String source;
  final String desc;
  final int ordering;
  final int pdist;

  /// 0 when the row belongs to the Paschal cycle only.
  final int month;
  final int day;
  final int pericopeIndex;
  final int sequence;

  bool get isFixed => pdist == 999;
}

class DayRow {
  const DayRow({
    required this.tradition,
    required this.rowId,
    required this.pdist,
    required this.month,
    required this.day,
    required this.title,
    required this.subtitle,
    required this.feastName,
    required this.feastLevel,
    required this.serviceNote,
    required this.fast,
    required this.fastException,
    required this.sequence,
  });

  /// 0 common / 1 slavic / 2 greek.
  final int tradition;
  final int rowId;
  final int pdist;

  /// 0 when the row belongs to the Paschal cycle only.
  final int month;
  final int day;
  final String title;
  final String subtitle;
  final String feastName;
  final int feastLevel;
  final String serviceNote;
  final int fast;
  final int fastException;
  final int sequence;

  String get fullTitle => subtitle.isEmpty ? title : '$title: $subtitle';

  bool get isFixed => pdist == 999;
  bool get isGreek => tradition == 2;
}

class CommemorationRow {
  const CommemorationRow({
    required this.dayRowId,
    required this.title,
    required this.ordering,
    required this.newStyle,
    required this.dayNative,
    required this.tradition,
    required this.sequence,
  });

  final int dayRowId;
  final String title;
  final int ordering;

  /// Modern commemorations anchored on the civil date even in Julian mode.
  final bool newStyle;
  final bool dayNative;

  /// 0 common / 1 slavic / 2 greek.
  final int tradition;
  final int sequence;
}

class LectionaryData {
  LectionaryData._();

  static const String assetPath = 'assets/data/orthocal_lectionary_slavic.json';

  factory LectionaryData.parse(String raw) {
    final bundle = jsonDecode(raw) as Map<String, dynamic>;
    final data = LectionaryData._();

    data.pericopes = [
      for (final r in (bundle['p'] as List).cast<List>())
        PericopeRow(r[0] as String, r[1] as String, r[2] as String),
    ];

    final readingsByPdist = <int, List<ReadingRow>>{};
    final readingsByFixed = <int, List<ReadingRow>>{};
    var seq = 0;
    for (final r in (bundle['r'] as List).cast<List>()) {
      final row = ReadingRow(
        traditionSlavic: r[0] == 1,
        source: r[1] as String,
        desc: r[2] as String,
        ordering: r[3] as int,
        pdist: r[4] as int,
        month: r[5] as int,
        day: r[6] as int,
        pericopeIndex: r[7] as int,
        sequence: seq++,
      );
      final key = row.isFixed ? row.month * 100 + row.day : row.pdist;
      (row.isFixed ? readingsByFixed : readingsByPdist)
          .putIfAbsent(key, () => [])
          .add(row);
    }
    data.readingsByPdist = readingsByPdist;
    data.readingsByFixed = readingsByFixed;

    final daysByPdist = <int, List<DayRow>>{};
    final daysByFixed = <int, List<DayRow>>{};
    for (final d in (bundle['d'] as List).cast<List>()) {
      final row = DayRow(
        tradition: d[0] as int,
        rowId: data.days.length,
        pdist: d[1] as int,
        month: d[2] as int,
        day: d[3] as int,
        title: d[4] as String,
        subtitle: d[5] as String,
        feastName: d[6] as String,
        feastLevel: d[7] as int,
        serviceNote: d[8] as String,
        fast: d[9] as int,
        fastException: d[10] as int,
        sequence: d[11] as int,
      );
      data.days.add(row);
      final key = row.isFixed ? row.month * 100 + row.day : row.pdist;
      (row.isFixed ? daysByFixed : daysByPdist)
          .putIfAbsent(key, () => [])
          .add(row);
    }
    data.daysByPdist = daysByPdist;
    data.daysByFixed = daysByFixed;

    final commsByDayRowId = <int, List<CommemorationRow>>{};
    final newStyleByCivil = <int, List<CommemorationRow>>{};
    var cseq = 0;
    for (final c in (bundle['c'] as List).cast<List>()) {
      final row = CommemorationRow(
        dayRowId: c[0] as int,
        title: c[1] as String,
        ordering: c[2] as int,
        newStyle: (c[3] as int) == 1,
        dayNative: (c[4] as int) == 1,
        tradition: c[5] as int,
        sequence: cseq++,
      );
      commsByDayRowId.putIfAbsent(row.dayRowId, () => []).add(row);
      if (row.newStyle && row.dayRowId < data.days.length) {
        final host = data.days[row.dayRowId];
        newStyleByCivil
            .putIfAbsent(host.month * 100 + host.day, () => [])
            .add(row);
      }
    }
    // Mirror upstream ordering: order_by('day_id', 'ordering').
    for (final list in commsByDayRowId.values) {
      list.sort((a, b) {
        final byOrdering = a.ordering.compareTo(b.ordering);
        return byOrdering != 0 ? byOrdering : a.sequence - b.sequence;
      });
    }
    data.commsByDayRowId = commsByDayRowId;
    data.newStyleByCivil = newStyleByCivil;
    return data;
  }

  final List<DayRow> days = [];
  late final List<PericopeRow> pericopes;
  late final Map<int, List<ReadingRow>> readingsByPdist;
  late final Map<int, List<ReadingRow>> readingsByFixed;
  late final Map<int, List<DayRow>> daysByPdist;
  late final Map<int, List<DayRow>> daysByFixed;
  late final Map<int, List<CommemorationRow>> commsByDayRowId;
  late final Map<int, List<CommemorationRow>> newStyleByCivil;

  List<ReadingRow> paschalReadings(int pdist) =>
      readingsByPdist[pdist] ?? const [];

  List<ReadingRow> fixedReadings(int month, int day) =>
      readingsByFixed[month * 100 + day] ?? const [];

  List<DayRow> paschalDays(int pdist) => daysByPdist[pdist] ?? const [];

  List<DayRow> fixedDays(int month, int day) =>
      daysByFixed[month * 100 + day] ?? const [];
}
