import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/app_database.dart';
import '../data/bible_book_reference.dart';
import '../data/bible_repository.dart';
import '../data/mk_feast_names.dart';
import '../data/orthocal_engine/orthocal_engine.dart';
import '../data/orthodox_calendar.dart';
import '../data/saint_repository.dart';
import '../models/bible.dart';
import '../models/calendar.dart';
import '../models/orthocal.dart';
import '../models/saint.dart';
import '../services/app_error.dart';
import '../services/app_preferences.dart';

enum OrthocalUiStateKind { loading, success, error }

/// A troparion, and the kontakion where the MPC prints one, under the name of
/// the feast or saint they are sung to.
typedef DayHymns = ({String name, String troparion, String? kontakion});

class OrthocalUiState {
  const OrthocalUiState.loading()
    : kind = OrthocalUiStateKind.loading,
      day = null,
      message = null;

  const OrthocalUiState.success(OrthocalDay this.day)
    : kind = OrthocalUiStateKind.success,
      message = null;

  const OrthocalUiState.error(String this.message)
    : kind = OrthocalUiStateKind.error,
      day = null;

  final OrthocalUiStateKind kind;
  final OrthocalDay? day;
  final String? message;
}

/// Main app state.
/// Computes the lectionary's day for a civil date.
typedef DayLoader = Future<OrthocalDay?> Function(int year, int month, int day);

class PravoslavenViewModel extends ChangeNotifier {
  PravoslavenViewModel({@visibleForTesting DayLoader? loadDay})
    : _loadDay = loadDay ?? OrthocalOfflineEngine.dayFor {
    _loadInitial();
  }

  final DayLoader _loadDay;

  SaintRepository? _saints;

  DateTime _selectedDate = DateTime.now();
  DailyCalendarState _calendarState = OrthodoxCalendar.getCalendarState(
    DateTime.now(),
  );
  OrthocalUiState _orthocalState = const OrthocalUiState.loading();
  Set<String> _favoritePrayerIds = {};

  DateTime get selectedDate => _selectedDate;
  DailyCalendarState get calendarState => _calendarState;
  OrthocalUiState get orthocalState => _orthocalState;
  Set<String> get favoritePrayerIds => _favoritePrayerIds;

  /// The day's commemorations as the MPC keeps them, each with the id of the
  /// saint it is, found once where the day is built.
  List<Commemoration> get commemorations => _commemorations;
  List<Commemoration> _commemorations = const [];

  /// The saints the catalogue lists, once the dataset has loaded.
  List<Saint> get saintCatalogue => _saints?.catalogue ?? const [];

  /// The saint with [id], once the dataset has loaded.
  Saint? saintById(String id) => _saints?.byId(id);

  /// Runs from the constructor, so nothing awaits it: a failure here is
  /// reported and the day still loads, rather than escaping as an
  /// unhandled error and leaving the spinner up.
  Future<void> _loadInitial() async {
    try {
      unawaited(OrthocalOfflineEngine.warmup());
      _saints = await SaintRepository.load();
      _monasticFasting = await AppPreferences.monasticFasting();
      _favoritePrayerIds = await AppDatabase.getFavoritePrayerIds();
    } catch (e, stack) {
      reportAppError(e, stack, context: 'PravoslavenViewModel._loadInitial');
    }
    notifyListeners();
    await loadOrthocalData(_selectedDate);
  }

  Future<List<Saint>> loadSaintCatalogue() async {
    _saints ??= await SaintRepository.load();
    return _saints!.catalogue;
  }

  // --- Calendar Actions ---

  void selectDate(DateTime date) {
    _selectedDate = DateTime(date.year, date.month, date.day);
    _calendarState = OrthodoxCalendar.getCalendarState(_selectedDate);
    notifyListeners();
    loadOrthocalData(_selectedDate);
  }

  void selectToday() {
    selectDate(DateTime.now());
  }

  /// Whether the fast shown is the monastic rule rather than the one kept in
  /// the world.
  bool get monasticFasting => _monasticFasting;
  bool _monasticFasting = false;

  Future<void> setMonasticFasting(bool enabled) async {
    _monasticFasting = enabled;
    _calendarState = OrthodoxCalendar.getCalendarState(
      _selectedDate,
      monastic: enabled ? _orthocalState.day : null,
    );
    notifyListeners();
    await AppPreferences.setMonasticFasting(enabled);
  }

  final Map<int, Future<List<DailyCalendarState>>> _monasticMonths = {};

  /// Every day of [month] by the monastic rule, for the month grid. The
  /// lectionary's days are worked out one at a time, so a month is loaded
  /// once and kept; a day the lectionary cannot give falls back to the rule
  /// kept in the world.
  Future<List<DailyCalendarState>> monasticMonth(DateTime month) {
    return _monasticMonths.putIfAbsent(
      month.year * 100 + month.month,
      () async {
        final days = DateTime(month.year, month.month + 1, 0).day;
        final states = <DailyCalendarState>[];
        for (var d = 1; d <= days; d++) {
          OrthocalDay? day;
          try {
            day = await _loadDay(month.year, month.month, d);
          } catch (_) {
            day = null;
          }
          states.add(
            OrthodoxCalendar.getCalendarState(
              DateTime(month.year, month.month, d),
              monastic: day,
            ),
          );
        }
        return states;
      },
    );
  }

  /// The troparia and kontakia of the day's feast and commemorations, as the
  /// MPC prints them under their житија.
  List<DayHymns> get hymns => _hymns;
  List<DayHymns> _hymns = const [];

  /// Bumped by each [loadOrthocalData]: swiping through days quickly starts
  /// several loads, and only the newest may publish its day.
  int _loadGeneration = 0;

  Future<void> loadOrthocalData(DateTime date) async {
    final generation = ++_loadGeneration;
    _orthocalState = const OrthocalUiState.loading();
    _hymns = const [];
    _commemorations = const [];
    notifyListeners();
    try {
      final day = await _loadDay(date.year, date.month, date.day);
      if (generation != _loadGeneration) return;
      if (day == null) {
        _orthocalState = const OrthocalUiState.error(_loadFailed);
      } else {
        final repository = _saints = await SaintRepository.load();
        final mpc = repository.commemorationsOn(
          day.year,
          day.month,
          day.day,
          date,
        );
        final sources = _hymnSources(repository, day, mpc);
        final shown = _shownCommemorations(day, mpc, sources);
        final hymns = <DayHymns>[
          for (final source in sources)
            if (source.troparion != null)
              (
                name: source.name,
                troparion: source.troparion!,
                kontakion: source.kontakion,
              ),
        ];
        if (generation != _loadGeneration) return;
        if (_monasticFasting) {
          _calendarState = OrthodoxCalendar.getCalendarState(
            date,
            monastic: day,
          );
        }
        _hymns = hymns;
        _commemorations = shown;
        _orthocalState = OrthocalUiState.success(day);
      }
    } catch (e, stack) {
      reportAppError(e, stack, context: 'loadOrthocalData');
      if (generation != _loadGeneration) return;
      _hymns = const [];
      _commemorations = const [];
      _orthocalState = const OrthocalUiState.error(_loadFailed);
    }
    notifyListeners();
  }

  static const String _loadFailed =
      'Неуспешно вчитување на календарот за овој ден.';

  /// One entry per житие of the day, the day's feasts first, with the id of
  /// the feast or saint it belongs to and the hymns it has, if any.
  static List<
    ({String id, bool feast, String name, String? troparion, String? kontakion})
  >
  _hymnSources(
    SaintRepository repository,
    OrthocalDay day,
    List<Saint> commemorations,
  ) {
    final seen = <String>{};
    final sources =
        <
          ({
            String id,
            bool feast,
            String name,
            String? troparion,
            String? kontakion,
          })
        >[];
    void add(
      String id,
      bool feast,
      String name,
      String? life,
      String? troparion,
      String? kontakion,
    ) {
      if (life == null || !seen.add(life)) return;
      sources.add((
        id: id,
        feast: feast,
        name: name,
        troparion: troparion,
        kontakion: kontakion,
      ));
    }

    for (final feast in repository.feastsOn(day.year, day.month, day.day)) {
      add(
        feast.id,
        true,
        feast.name,
        feast.life ?? feast.textKey,
        feast.troparion,
        feast.kontakion,
      );
    }
    for (final saint in _withoutRepeats(commemorations)) {
      add(
        saint.id,
        false,
        saint.name,
        saint.life ?? saint.textKey,
        saint.troparion,
        saint.kontakion,
      );
    }
    return sources;
  }

  /// The saints of [mpc] with the MPC's repeats dropped, in its order: two
  /// names for one saint are listed once.
  static List<Saint> _withoutRepeats(List<Saint> mpc) {
    final byName = {for (final saint in mpc) saint.name: saint};
    return [
      for (final name in MkFeastNames.dedupe([for (final s in mpc) s.name]))
        byName[name]!,
    ];
  }

  /// The day's commemorations: the day's feast or heading saint first, then
  /// the MPC's saints.
  ///
  /// The two calendars are both valid recensions but they do not agree: on the
  /// same Julian day the lectionary names a Russian or American saint about a
  /// third of the time, and it carries 922 commemorations a year against the
  /// MPC's 1,259. This app follows the MPC. The dataset also holds the few days
  /// the MPC leaves to the feast alone, with the lectionary's saints for them,
  /// chosen when it was built.
  ///
  /// The feast of the dataset leads, a row of its own where the MPC lists no
  /// saint for it. A saint the day's heading already names stays, but moves up
  /// to lead too, so that 2 August reads the Prophet Elijah once, first, and
  /// not again further down.
  List<Commemoration> _shownCommemorations(
    OrthocalDay day,
    List<Saint> mpc,
    List<
      ({
        String id,
        bool feast,
        String name,
        String? troparion,
        String? kontakion,
      })
    >
    sources,
  ) {
    final headings = MkFeastNames.dayLines(
      _calendarState.feastName,
      day.feasts,
    );
    final saints = _withoutRepeats(mpc);
    // A feast the MPC also lists as a saint is that saint's row: it opens the
    // saint's page, with the life as well as the hymns.
    final feasts = [
      for (final source in sources)
        if (source.feast &&
            !saints.any(
              (saint) => MkFeastNames.restates(source.name, saint.name),
            ))
          Commemoration(
            id: source.id,
            name: source.name,
            isFeast: true,
            ofTheDay: true,
          ),
    ];
    bool ofTheDay(Saint saint) =>
        headings.any((heading) => MkFeastNames.restates(heading, saint.name)) ||
        sources.any(
          (source) =>
              source.feast && MkFeastNames.restates(source.name, saint.name),
        );
    return [
      ...feasts,
      for (final saint in saints)
        if (ofTheDay(saint))
          Commemoration(id: saint.id, name: saint.name, ofTheDay: true),
      for (final saint in saints)
        if (!ofTheDay(saint)) Commemoration(id: saint.id, name: saint.name),
    ];
  }

  // --- Prayer Actions ---

  Future<void> toggleFavoritePrayer(String prayerId) async {
    final isFav = _favoritePrayerIds.contains(prayerId);
    if (isFav) {
      await AppDatabase.deleteFavorite(prayerId);
      _favoritePrayerIds = {..._favoritePrayerIds}..remove(prayerId);
    } else {
      await AppDatabase.insertFavorite(prayerId);
      _favoritePrayerIds = {..._favoritePrayerIds, prayerId};
    }
    notifyListeners();
  }

  // --- Reading / Localization helpers ---

  /// The Macedonian verses of a reading, across every chapter it spans.
  /// Empty when the reference cannot be resolved, a composite reading among
  /// them.
  Future<List<Verse>> getMacedonianVersesForReference(String display) async {
    final parsed = BibleBookReference.parse(display);
    final bookNumber = parsed?.bookNumber;
    if (parsed == null || bookNumber == null) return const [];
    try {
      return [
        for (final chapter in parsed.chapters)
          for (final verse in await BibleRepository.getVerses(
            bookNumber,
            chapter,
          ))
            if (parsed.includes(chapter, verse.verse)) verse,
      ];
    } catch (e, stack) {
      reportAppError(e, stack, context: 'getMacedonianVersesForReference');
      return const [];
    }
  }

  String localizeReference(String? display) =>
      BibleBookReference.localizeReference(display);
}
