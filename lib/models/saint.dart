/// Models for saints, as `assets/data/saints.json` holds them.
///
/// That file is built ahead of time by tool/build_saints.py: every saint has a
/// stable id, and the app looks a saint up by it. Nothing at run time matches
/// names by their words.
library;

import 'package:intl/intl.dart';

/// Shown under any life taken from the MPC.
const String kMpcLifeCredit =
    'Житие: Македонска Православна Црква — Охридска Архиепископија';

/// The life as plain text, its paragraphs kept: line breaks and HTML paragraph
/// tags become blank lines, other whitespace a single space.
String cleanLifeText(String life) =>
    life
        .replaceAll(RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<\s*/\s*p\s*>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'[ \t\r\f\v ]+'), ' ')
        .split('\n')
        .map((line) => line.trim())
        .join('\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();

/// The hand-written page of one of the five saints that have one: its own
/// troparion, and a life that stands in where no other life is held.
class SaintPage {
  const SaintPage({
    required this.feastDay,
    required this.troparion,
    required this.life,
  });

  factory SaintPage.fromJson(Map<String, dynamic> json) => SaintPage(
    feastDay: json['feast_day'] as String,
    troparion: json['troparion'] as String,
    life: json['life'] as String,
  );

  final String feastDay;
  final String troparion;
  final String life;
}

/// One saint, or one commemoration the MPC keeps.
class Saint {
  Saint({
    required this.id,
    required this.name,
    this.month,
    this.day,
    this.movable,
    this.english,
    this.aliases = const [],
    this.onMpc = true,
    this.inCatalog = false,
    this.feastNote,
    this.life,
    this.textKey,
    this.lifeSource,
    this.troparion,
    this.kontakion,
    this.title,
    this.lesson,
    this.page,
  }) : searchKey = [
         name,
         if (english != null) english,
         ...aliases,
       ].map((n) => n.toLowerCase()).join('\n');

  factory Saint.fromJson(Map<String, dynamic> json) => Saint(
    id: json['id'] as String,
    name: json['name'] as String,
    month: json['month'] as int?,
    day: json['day'] as int?,
    movable: (json['movable'] as Map<String, dynamic>?)?.cast<String, Object>(),
    english: json['english'] as String?,
    aliases: [
      for (final a in json['aliases'] as List? ?? const []) a as String,
    ],
    onMpc: json['on_mpc'] as bool? ?? true,
    inCatalog: json['in_catalog'] as bool? ?? false,
    feastNote: json['feast_note'] as String?,
    life: json['life'] as String?,
    textKey: json['text_key'] as String?,
    lifeSource: json['life_source'] as String?,
    troparion: json['troparion'] as String?,
    kontakion: json['kontakion'] as String?,
    title: json['title'] as String?,
    lesson: json['lesson'] as String?,
    page:
        json['page'] == null
            ? null
            : SaintPage.fromJson(json['page'] as Map<String, dynamic>),
  );

  /// Stable across rebuilds: the Julian day and a slug of the name.
  final String id;

  /// The MPC's wording, the name shown.
  final String name;

  /// The Julian (church) month and day, null for a movable commemoration and
  /// for a saint the catalog gives no day.
  final int? month;
  final int? day;

  /// `{pascha: 39}` or `{civil: first-sunday-of-october}` for a commemoration
  /// that moves; null otherwise.
  final Map<String, Object>? movable;

  /// The catalog's English name, where there is one.
  final String? english;

  /// Other wordings of the name, Macedonian and English.
  final List<String> aliases;

  /// Whether the MPC's calendar keeps this saint. Catalog saints it does not
  /// are listed in the saints catalogue only.
  final bool onMpc;

  /// Whether the saints catalogue lists this saint.
  final bool inCatalog;

  /// When a saint with no fixed day is kept ("на Спасовден").
  final String? feastNote;

  /// The житие, verbatim, a troparion and kontakion at its foot included.
  final String? life;

  /// Stands for a житие that is not shipped, so that two entries that shared
  /// one are still told to be one.
  final String? textKey;

  /// `mpc`, `catalog` or `local`; null when there is no life.
  final String? lifeSource;
  final String? troparion;
  final String? kontakion;

  /// From the hand-written page, where the saint has one.
  final String? title;
  final String? lesson;
  final SaintPage? page;

  /// Every wording of the name, lowercased once at load. The catalogue holds
  /// about 1,700 saints and is filtered on every keystroke.
  final String searchKey;

  /// Whether the record holds a житие. The MPC prints "..." for one of them,
  /// which is a gap, not a text, so a life needs a letter to count.
  bool get hasLife {
    final text = life;
    if (text == null) return false;
    // The troparion and kontakion printed at the foot are not the life.
    final foot = RegExp(r'\n\n(Тропар|Кондак)\n').firstMatch(text);
    final body = foot == null ? text : text.substring(0, foot.start);
    return RegExp(r'\p{L}', unicode: true).hasMatch(body);
  }
}

/// A feast the MPC prints a житие for, named as the MPC names it. Kept apart
/// from the saints: the calendar names feasts itself, and these are only the
/// source of the day's troparia.
class Feast {
  const Feast({
    required this.id,
    required this.name,
    this.month,
    this.day,
    this.pascha,
    this.life,
    this.textKey,
    this.troparion,
    this.kontakion,
  });

  factory Feast.fromJson(Map<String, dynamic> json) => Feast(
    id: json['id'] as String,
    name: json['name'] as String,
    month: json['month'] as int?,
    day: json['day'] as int?,
    pascha: json['pascha'] as int?,
    life: json['life'] as String?,
    textKey: json['text_key'] as String?,
    troparion: json['troparion'] as String?,
    kontakion: json['kontakion'] as String?,
  );

  final String id;
  final String name;

  /// The Julian date of a fixed feast.
  final int? month;
  final int? day;

  /// Days from Pascha, for a movable one.
  final int? pascha;

  /// The whole житие, which is how two entries are told to be one text.
  final String? textKey;

  final String? life;
  final String? troparion;
  final String? kontakion;
}

/// A commemoration of the day as the calendar shows it: the name, and the
/// saint it is, found once where the day is built.
class Commemoration {
  const Commemoration({
    required this.id,
    required this.name,
    this.isFeast = false,
    this.ofTheDay = false,
  });

  /// The id of the saint, or of the feast when [isFeast].
  final String id;
  final String name;

  /// A feast of the dataset (Воведение, Богојавление), not a saint: it has no
  /// saint page, its hymns open on the hymns page.
  final bool isFeast;

  /// The feast the day is kept for, or the saint its heading names. Listed
  /// first.
  final bool ofTheDay;
}

/// "9 август (27 јули по стар стил)". The catalog keeps the Julian church
/// date; the civil date is 13 days on until 2100.
String feastDates(int month, int day) {
  final julian = DateTime.utc(2000, month, day);
  final civil = julian.add(const Duration(days: 13));
  final format = DateFormat('d MMMM', 'mk');
  return '${format.format(civil)} (${format.format(julian)} по стар стил)';
}

/// "Спомен: 9 август (27 јули по стар стил)".
String feastLabel(int month, int day) => 'Спомен: ${feastDates(month, day)}';

/// The feast line for [entry], or null when it records none. With [prefix]
/// false the "Спомен: " is left off, as a list row has it.
String? feastOf(Saint entry, {bool prefix = true}) {
  final head = prefix ? 'Спомен: ' : '';
  if (entry.month != null && entry.day != null) {
    return '$head${feastDates(entry.month!, entry.day!)}';
  }
  final note = entry.feastNote;
  return note == null ? null : '$head$note';
}

/// What a saint's page shows of the record: the life without the troparion
/// and kontakion the MPC prints at its foot (they are shown apart, in their
/// own card), and those two.
class SaintReading {
  const SaintReading({this.life, this.troparion, this.kontakion});

  factory SaintReading.of(Saint saint) {
    var life =
        saint.hasLife ? cleanLifeText(saint.life!) : saint.page?.life.trim();
    final troparion =
        _nonEmpty(saint.troparion) ?? _nonEmpty(saint.page?.troparion);
    final kontakion = _nonEmpty(saint.kontakion);
    if (life != null &&
        saint.hasLife &&
        (troparion != null || kontakion != null)) {
      final foot = RegExp(r'\n\n(Тропар|Кондак)\n').firstMatch(life);
      if (foot != null) life = life.substring(0, foot.start).trim();
    }
    return SaintReading(
      life: life == null || life.isEmpty ? null : life,
      troparion: troparion,
      kontakion: kontakion,
    );
  }

  final String? life;
  final String? troparion;
  final String? kontakion;

  static String? _nonEmpty(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }
}
