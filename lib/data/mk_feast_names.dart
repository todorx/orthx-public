/// Macedonian names for the feasts the offline engine resolves.
///
/// `SlavicDay` computes a `feasts` list for every day, but the lectionary
/// spells them in English, so until now `toOrthocalDay` dropped the list and
/// the app never showed them. These are every string the engine can emit over
/// its whole 2020-2035 range; `orthocal_feast_names_test.dart` fails if the
/// engine gains one that is not translated here.
library;

class MkFeastNames {
  const MkFeastNames._();

  static const Map<String, String> _names = {
    // Placeholder: the real table is not part of the public source.
    'placeholder feast': 'Placeholder feast',
  };

  /// Feasts of the American lectionary that the MPC does not keep as a
  /// heading: Russian and American saints, and the OCA's own movable days.
  /// Matched on the lectionary's English name, before translation. They stay
  /// in the day's list of saints; only the heading is dropped.
  static const Set<String> _notKept = {
    'all saints of america, all saints of russia',
    'day of rejoicing (radonitsa)',
    'great prince vladimir, equal-to-the-apostles, enlightener of the lands of rus',
    'martyrs boris and gleb, passionbearers',
    'new martyrs and confessors of russia',
    'repose st innocent, metr. moscow and apostle to americas',
    'repose st. tikhon, patriarch of moscow, enlightener n. america',
    'repose ven. herman of alaska, wonderworker of all america',
    'repose of st jacob netsvetov, enlightener of the peoples of alaska',
    'repose of st. john of kronstadt',
    'repose of ven. sergius of radonezh',
    'rt. blv. great prince alexander nevsky',
    'st raphael bishop of brooklyn',
    'synaxis of the holy unmercenaries',
    'trans. rel. boris and gleb',
    'unc. rel. ven. seraphim of sarov',
    'ven. anthony of the kiev caves',
    'ven. job of pochaev',
    'ven. theodosius, abbot of the kiev caves',
  };

  static String _key(String value) =>
      value
          .trim()
          .replaceAll(RegExp(r'\.$'), '')
          .replaceAll('’', "'")
          .replaceAll(RegExp(r'\s+'), ' ')
          .toLowerCase();

  /// True when [feast] has a Macedonian name. The test suite uses this to
  /// catch a lectionary update that adds an untranslated feast.
  static bool has(String feast) => _names.containsKey(_key(feast));

  /// The Macedonian name for [feast]. Falls back to the English, which is
  /// still better than dropping the day's feast entirely.
  static String localize(String feast) => _names[_key(feast)] ?? feast;

  /// Every feast with a Macedonian name, for [feasts] in engine order and
  /// without repeats.
  static List<String> localizeAll(Iterable<String> feasts) {
    final seen = <String>{};
    final result = <String>[];
    for (final feast in feasts) {
      final name = localize(feast);
      if (name.isNotEmpty && seen.add(name)) result.add(name);
    }
    return result;
  }

  /// The feast lines for a day: the hand-kept Macedonian name first, then any
  /// the lectionary resolved that it does not already say.
  ///
  /// The two sources word the same feast differently -- "Свети Великомаченик
  /// Димитриј (Митровден)" against "Свети великомаченик Димитриј" -- so
  /// without this the great feasts print twice.
  static List<String> dayLines(String? handName, Iterable<String>? feasts) {
    final named = handName?.trim();
    final lines = <String>[
      if (named != null && named.isNotEmpty) named,
      ...localizeAll(
        (feasts ?? const <String>[]).where(
          (feast) => !_notKept.contains(_key(feast)),
        ),
      ),
    ];
    final kept = <String>[];
    for (final line in lines) {
      if (kept.any((earlier) => sameFeast(earlier, line))) {
        continue;
      }
      kept.add(line);
    }
    return kept;
  }

  /// Whether two feast lines name the same feast.
  ///
  /// A day has one principal feast, so two feast lines that share any
  /// identifying word are the same one under two wordings -- "Свети
  /// Великомаченик Георгиј (Ѓурѓовден)" and "Свети великомаченик и
  /// победоносец Георгиј Чудотворец". That licence is only safe between
  /// feasts; two commemorations can share a name and be different saints, so
  /// [sameLine] stays strict for those.
  static bool sameFeast(String a, String b) {
    final first = _identity(a);
    final second = _identity(b);
    if (first.isEmpty || second.isEmpty) return sameLine(a, b);
    return first.intersection(second).isNotEmpty;
  }

  /// Whether [heading] already says what [commemoration] says, so listing the
  /// commemoration under it would only repeat it.
  ///
  /// Stricter than [sameFeast]: sharing one word is not enough, because "Свети
  /// четириесет маченици во Севастија" and "Светите славни Четириесет битолски
  /// преподобномаченици" fall on the same day and are not the same people.
  static bool restates(String heading, String commemoration) {
    final head = _identity(heading);
    final said = _identity(commemoration);
    if (head.isEmpty || said.isEmpty) return sameLine(heading, commemoration);
    if (said.difference(head).isEmpty) return true;
    return head.intersection(said).length >= 2;
  }

  /// The words in a name that carry its identity, for callers outside this
  /// class. The folding is the same one the feast comparisons use.
  static Set<String> identityWords(String value) => _identity(value);

  /// The words in a name that carry its identity. Ranks, honorifics and the
  /// names of the Lord and the Theotokos appear in too many feasts to tell
  /// any two of them apart.
  static Set<String> _identity(String value) =>
      _fold(value)
          .split(' ')
          .where((word) => word.length >= 5 && !_generic.contains(word))
          .map(_stem)
          .toSet();

  /// Drops a trailing inflection from a long word, so "Првоповиканиот" and
  /// "Првоповикан" are one word. Only applied when comparing names, never to
  /// anything shown on screen.
  static String _stem(String word) {
    if (word.length <= 8) return word;
    for (final suffix in const ['иот', 'ите', 'от', 'то', 'та', 'и', 'а']) {
      if (word.endsWith(suffix) && word.length - suffix.length >= 7) {
        return word.substring(0, word.length - suffix.length);
      }
    }
    return word;
  }

  static const Set<String> _generic = {
    'свет',
    'преподобен',
    'преподобна',
    'преподобни',
    'маченик',
    'маченичка',
    'маченици',
    'великомаченик',
    'великомаченичка',
    'свештеномаченик',
    'свештеномаченици',
    'новомаченик',
    'првомаченик',
    'страстотрпец',
    'праведен',
    'праведна',
    'блажен',
    'блажена',
    'блажениот',
    'архиепископ',
    'епископ',
    'митрополит',
    'патријарх',
    'игумен',
    'игуменија',
    'архимандрит',
    'свештеник',
    'презвитер',
    'ѓакон',
    'архиѓакон',
    'монах',
    'монахиња',
    'пустиник',
    'подвижник',
    'исповедник',
    'чудотворец',
    'апостол',
    'апостоли',
    'пророк',
    'пророчица',
    'јуродив',
    'царица',
    'кнегиња',
    'господ',
    'исус',
    'христос',
    'христово',
    'нашиот',
    'нашата',
    'пресвета',
    'богородица',
    'велики',
    'велика',
    'голем',
    'голема',
  };

  /// [lines] with blanks and exact repeats removed, order kept.
  ///
  /// Exact only. The lines are the MPC's own list for a day, where every
  /// entry is a different commemoration, and matching them loosely took out
  /// saints who share a name: "Свети Прокопиј Јуродив" went as a restatement
  /// of "Светиот великомаченик Прокопиј", "Светиот праведен Артемиј" as one
  /// of "Светиот великомаченик Артемиј", each with its troparion.
  static List<String> dedupe(Iterable<String> lines) {
    final seen = <String>{};
    return [
      for (final line in lines)
        if (line.trim().isNotEmpty &&
            seen.add(line.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase()))
          line,
    ];
  }

  /// Whether two lines name the same thing.
  ///
  /// Conservative by design: one folded name has to contain the other whole,
  /// so "Свети Јован Златоуст" matches "Свети Јован Златоуст, архиепископ
  /// Цариградски" but not "Свети Јован Крстител", and "Успение на Пресвета
  /// Богородица" does not swallow "Собор на Пресвета Богородица".
  static bool sameLine(String a, String b) {
    final first = _fold(a);
    final second = _fold(b);
    if (first.isEmpty || second.isEmpty) return false;
    if (first == second) return true;
    if (_aliased(first, second)) return true;
    final shorter = first.length <= second.length ? first : second;
    final longer = first.length <= second.length ? second : first;
    return longer == shorter ||
        longer.startsWith('$shorter ') ||
        longer.endsWith(' $shorter') ||
        longer.contains(' $shorter ');
  }

  /// The one pair no rule catches: the two traditions name Pascha with no word
  /// in common beyond "Велигден", which is also in half the Bright Week names.
  static bool _aliased(String a, String b) {
    const pascha = 'воскресение';
    return a.contains(pascha) &&
        b.contains(pascha) &&
        a.contains('велигден') &&
        b.contains('велигден');
  }

  /// Lowercase, Cyrillic only, honorifics and the definite article collapsed,
  /// so "Преображението" and "Преображение" fold together.
  static String _fold(String value) {
    // Word by word rather than by regexp: Dart's \b is defined on ASCII word
    // characters, so `\bсвети\b` never matches Cyrillic and the honorifics
    // went through uncollapsed.
    const honorifics = {
      'свети',
      'светиот',
      'светите',
      'света',
      'светата',
      'свв',
      'св',
    };
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^а-шѓјљњќџѕ ]'), ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) {
          if (honorifics.contains(word)) return 'свет';
          if (word.length > 7 &&
              (word.endsWith('то') ||
                  word.endsWith('от') ||
                  word.endsWith('та'))) {
            return word.substring(0, word.length - 2);
          }
          return word;
        })
        .join(' ');
  }
}
