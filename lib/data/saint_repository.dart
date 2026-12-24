import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/saint.dart';
import 'orthocal_engine/calendar_math.dart';

/// Every saint the app knows, read from `assets/data/saints.json`.
///
/// That file is built ahead of time by tool/build_saints.py, which joins the
/// MPC calendar, the MPC's житија, the Orthocal catalog and the five
/// hand-written pages once, by rules that never guess. A saint is found here
/// by its id; a commemoration of the day is turned into its saint at one place,
/// [resolve], from the Julian day and the MPC's name for it. Nothing matches
/// names by their words.
///
/// The asset is large (~7 MB), so it is decoded once, on a background
/// isolate, and shared by everything that asks.
class SaintRepository {
  SaintRepository._({
    required Map<String, Saint> saints,
    required Map<String, List<String>> days,
    required List<Feast> feasts,
    required Map<String, (String, String)> lectionary,
  }) : _saints = saints,
       _days = days,
       _feasts = feasts,
       _lectionary = lectionary {
    _movable = [
      for (final saint in saints.values)
        if (saint.movable != null) saint,
    ];
    _catalogue = [
      for (final saint in saints.values)
        if (saint.inCatalog) saint,
    ]..sort((a, b) {
      final byName = macedonianSortKey(
        a.name,
      ).compareTo(macedonianSortKey(b.name));
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
  }

  /// Builds the repository from the decoded JSON. [load] does this on a
  /// background isolate; tests may call it directly.
  factory SaintRepository.fromJson(Map<String, dynamic> json) {
    final saints = <String, Saint>{
      for (final s in json['saints'] as List)
        (s as Map<String, dynamic>)['id'] as String: Saint.fromJson(s),
    };
    final days = <String, List<String>>{
      for (final e in (json['days'] as Map<String, dynamic>).entries)
        e.key: [for (final id in e.value as List) id as String],
    };
    final feasts = [
      for (final f in json['feasts'] as List)
        Feast.fromJson(f as Map<String, dynamic>),
    ];
    final lectionary = <String, (String, String)>{
      for (final e in (json['lectionary'] as Map<String, dynamic>).entries)
        e.key: ((e.value as List)[0] as String, (e.value as List)[1] as String),
    };
    return SaintRepository._(
      saints: saints,
      days: days,
      feasts: feasts,
      lectionary: lectionary,
    );
  }

  static const String _assetName = 'assets/data/saints.json';

  static Future<SaintRepository>? _instance;

  /// The shared repository, read from the bundled asset once.
  static Future<SaintRepository> load() => _instance ??= _loadAsset();

  static Future<SaintRepository> _loadAsset() async {
    // Loaded as bytes rather than as a string: `loadString` would hand the main
    // isolate a 7 MB string only for it to be copied straight back out to the
    // parsing isolate. Transferring the bytes skips both copies.
    final bytes = await rootBundle.load(_assetName);
    // The raw JSON is only needed for this one parse; keeping it in the bundle
    // cache would hold several megabytes for the app's lifetime.
    rootBundle.evict(_assetName);
    final transfer = TransferableTypedData.fromList([
      Uint8List.sublistView(bytes),
    ]);
    return compute(_parse, transfer);
  }

  final Map<String, Saint> _saints;
  final Map<String, List<String>> _days;
  final List<Feast> _feasts;
  final Map<String, (String, String)> _lectionary;
  late final List<Saint> _movable;
  late final List<Saint> _catalogue;

  static String _dayKey(int month, int day) =>
      '${month.toString().padLeft(2, '0')}${day.toString().padLeft(2, '0')}';

  /// The saint with [id], or null.
  Saint? byId(String id) => _saints[id];

  /// The saints the MPC calendar keeps on a Julian (church) [month] and [day],
  /// in the MPC's order; empty when it leaves the day to the feast alone.
  List<Saint> saintsOn(int month, int day) => [
    for (final id in _days[_dayKey(month, day)] ?? const <String>[])
      _saints[id]!,
  ];

  /// The commemorations the MPC moves with Pascha or with the civil calendar,
  /// for a day [paschaDistance] days from Pascha that is the civil [date].
  ///
  /// Спасе and Спаса of Vishni are kept on Спасовден, the 39th day after
  /// Pascha, and the synaxis of all Macedonian saints on the first Sunday of
  /// October (the archived calendars put it on 4 October 2015, 2 October 2016
  /// and 1 October 2017, so it cannot sit on a Julian day).
  List<Saint> movableOn({
    required int paschaDistance,
    required DateTime date,
  }) => [
    for (final saint in _movable)
      if (saint.movable!['pascha'] == paschaDistance ||
          (saint.movable!['civil'] == 'first-sunday-of-october' &&
              date.month == 10 &&
              date.day <= 7 &&
              date.weekday == DateTime.sunday))
        saint,
  ];

  /// Everything the MPC keeps on a day: its Julian date's saints, then those
  /// that move. [year], [month] and [day] are the Julian date of the civil
  /// [date].
  List<Saint> commemorationsOn(int year, int month, int day, DateTime date) {
    final (distance, _) = computeJulianPaschaDistance(year, month, day);
    return [
      ...saintsOn(month, day),
      ...movableOn(paschaDistance: distance, date: date),
    ];
  }

  /// The saint a commemoration is: the one the MPC calls [name] on the Julian
  /// [month] and [day], among that day's saints and the movable ones. The only
  /// place a name is turned into a saint. Null when the day has no such name.
  Saint? resolve(int month, int day, String name) {
    for (final saint in saintsOn(month, day)) {
      if (saint.name == name) return saint;
    }
    for (final saint in _movable) {
      if (saint.name == name) return saint;
    }
    return null;
  }

  /// The feasts of a Julian date that the MPC publishes a житие for, the
  /// movable feast first.
  List<Feast> feastsOn(int year, int month, int day) {
    final (distance, _) = computeJulianPaschaDistance(year, month, day);
    return [
      for (final feast in _feasts)
        if (feast.pascha == distance) feast,
      for (final feast in _feasts)
        if (feast.month == month && feast.day == day) feast,
    ];
  }

  /// The saints the catalogue lists, in the Macedonian alphabet.
  List<Saint> get catalogue => _catalogue;

  /// Every saint, for tests and tools.
  Iterable<Saint> get all => _saints.values;

  /// The lectionary's own English title for a saint, as the offline engine
  /// emits it, in Macedonian; null when the table has none.
  ///
  /// Only the days the MPC calendar leaves to the feast alone read the
  /// lectionary's saints at all.
  String? lectionaryName(String english) => _lectionaryEntry(english)?.$1;

  /// The saint the lectionary's English title stands for, or null.
  Saint? lectionarySaint(String english) {
    final id = _lectionaryEntry(english)?.$2;
    return id == null || id.isEmpty ? null : _saints[id];
  }

  (String, String)? _lectionaryEntry(String english) {
    final exact = _lectionary[normalize(english)];
    if (exact != null) return exact;
    // A repose year or the like in a closing parenthesis is not part of it.
    return _lectionary[normalize(
      english.replaceAll(RegExp(r'\s*\([^)]*\)\s*\.?$'), ''),
    )];
  }

  /// The key the lectionary table is stored under.
  static String normalize(String value) =>
      value
          .trim()
          .replaceAll(RegExp(r'\.$'), '')
          .replaceAll('’', '\'')
          .replaceAll(RegExp(r'\s+'), ' ')
          .toLowerCase();
}

/// Runs on a background isolate via [compute]; must stay top-level.
SaintRepository _parse(TransferableTypedData transfer) =>
    SaintRepository.fromJson(
      json.fuse(utf8).decode(transfer.materialize().asUint8List())
          as Map<String, dynamic>,
    );

/// The Macedonian alphabet, in order. Code-unit order puts ѓ, ѕ, ј, љ, њ, ќ
/// and џ after ш, so "Ѓорѓи" would sort after "Шишман".
const String _alphabet = 'абвгдѓежзѕијклљмнњопрстќуфхцчџш';

/// Sorts by the Macedonian alphabet, with names that open on a number ("120
/// Маченици Персиски") after the letters rather than before them.
String macedonianSortKey(String name) {
  final lower = name.toLowerCase();
  // Letters map to U+2000 onward; U+FFFF ahead of a number outranks them.
  final out = StringBuffer(
    RegExp(r'^\d').hasMatch(lower) ? String.fromCharCode(0xFFFF) : '',
  );
  for (final rune in lower.runes) {
    final i = _alphabet.indexOf(String.fromCharCode(rune));
    out.writeCharCode(i < 0 ? rune : 0x2000 + i);
  }
  return out.toString();
}
