/// Turning the app's texts into what the Macedonian voice should say: marks
/// that are for the eye only are taken out, abbreviations are written out,
/// and long texts are cut into sentences, each one utterance the reader can
/// step back and forth between.
library;

import '../data/bible_book_reference.dart';

/// Utterances longer than this are cut at a comma or a semicolon.
const int kMaxUtteranceLength = 320;

final RegExp _spaces = RegExp(r'[ \t   ]+');

/// A numbered line or verse: "1. Верувам", "12) И животот".
final RegExp _leadingNumber = RegExp(
  r'^[ \t]*\d{1,3}[.)][ \t]+',
  multiLine: true,
);

/// "(Рим. 16, 7)", "(Матеј 19:21)", "(330-379)": a reference or a date in
/// brackets, which would be read as a string of numbers.
final RegExp _bracketedNumbers = RegExp(r'\s*\([^()]*\d[^()]*\)');

/// "(Пролог)" and the other sources the lives end on.
final RegExp _sourceNote = RegExp(
  r'\s*\((?:[Оо]хридски\s+)?(?:[Пп]ролог|[Гг]олем\s+(?:хоролог|часослов)|'
  r'[Сс]инаксарион|[Сс]инаксар|[Мм]инеј|[Жж]итија\s+на\s+светиите)\)',
);

/// Editorial notes in square brackets.
final RegExp _squareNote = RegExp(r'\s*\[[^\]]*\]');

/// Footnote marks, crosses and the like.
final RegExp _marks = RegExp(r'[*†‡✝✞☦☩✠+¹²³⁴⁵⁶⁷⁸⁹⁰]');

final RegExp _tags = RegExp(r'<[^>]*>');

/// "Св." before a word, with the word: the word decides Свети, Света or Свето.
final RegExp _saintAbbreviation = RegExp(
  r'(?<![\p{L}])([Сс])в\.\s*(\p{L}+)',
  unicode: true,
);

/// Female names and feminine nouns that follow "Св." in the lives. A name
/// ending in -ија is taken as female unless it is in [_maleIja].
const Set<String> _feminine = {
  'ана',
  'анастасија',
  'варвара',
  'гора',
  'еуфимија',
  'ирина',
  'кирјакија',
  'матрона',
  'марина',
  'неделја',
  'недела',
  'параскева',
  'петка',
  'пелагија',
  'тајна',
  'таиса',
  'теоктиста',
  'троица',
  'тројца',
  'људмила',
  'злата',
  'земја',
  'харитина',
  'црква',
  'богородица',
  'зоа',
  'покајничка',
  'великомаченичка',
  'маченичка',
  'преподобна',
  'праведна',
  'мироносица',
  'кикилија',
  'текла',
  'фотина',
  'фебронија',
  'христина',
  'јулијана',
  'сосана',
  'сусана',
  'теодора',
  'евдокија',
  'февронија',
};

const Set<String> _maleIja = {
  'илија',
  'захарија',
  'јеремија',
  'исаија',
  'софонија',
  'авдија',
  'тобија',
  'азарија',
  'ананија',
  'варахија',
  'неемија',
  'урија',
  'матија',
  'лукија',
};

/// Neuter nouns: "Св. Писмо" is Свето Писмо.
bool _isNeuter(String word) =>
    word == 'писмо' ||
    word == 'евангелие' ||
    word == 'предание' ||
    word.endsWith('ние') ||
    word.endsWith('ње') ||
    word.endsWith('ие');

bool _isFeminine(String word) =>
    _feminine.contains(word) ||
    (word.endsWith('ија') && !_maleIja.contains(word));

String _saintWord(String initial, String next) {
  final lower = next.toLowerCase();
  final ending = _isNeuter(lower) ? 'о' : (_isFeminine(lower) ? 'а' : 'и');
  return '$initialвет$ending';
}

/// Abbreviations written out, in the order they are tried. Each pattern sees
/// the text after the ones before it have run.
final List<(RegExp, String)> _abbreviations = [
  (RegExp(r'(?<![\p{L}])[Пп]ресв\.\s*', unicode: true), 'Пресвета '),
  (RegExp(r'(?<![\p{L}])[Сс]вв\.\s*', unicode: true), 'Свети '),
  (RegExp(r'(?<![\p{L}])т\.\s?е\.', unicode: true), 'тоа е'),
  (RegExp(r'(?<![\p{L}])т\.\s?н\.', unicode: true), 'таканаречениот'),
  (RegExp(r'(?<![\p{L}])итн\.', unicode: true), 'и така натаму.'),
  (RegExp(r'(?<![\p{L}])и\s+др\.', unicode: true), 'и други.'),
  (RegExp(r'(?<=\d)\s*г\.(?=\s*[\p{Ll},;:)–—-])', unicode: true), ' година'),
  (RegExp(r'(?<=\d)\s*г\.', unicode: true), ' година.'),
  (RegExp(r'(?<![\p{L}])г\.\s*(?=\p{Lu})', unicode: true), 'господин '),
  (RegExp(r'(?<![\p{L}])о\.\s*(?=\p{Lu})', unicode: true), 'отец '),
  (RegExp(r'(?<![\p{L}])гл\.', unicode: true), 'глава'),
  (RegExp(r'(?<![\p{L}])ап\.\s*(?=\p{Lu})', unicode: true), 'апостол '),
];

const List<String> _ordinals = [
  '',
  'првиот',
  'вториот',
  'третиот',
  'четвртиот',
  'петтиот',
  'шестиот',
  'седмиот',
  'осмиот',
  'деветтиот',
  'десеттиот',
  'единаесеттиот',
  'дванаесеттиот',
  'тринаесеттиот',
  'четиринаесеттиот',
  'петнаесеттиот',
  'шеснаесеттиот',
  'седумнаесеттиот',
  'осумнаесеттиот',
  'деветнаесеттиот',
  'дваесеттиот',
  'дваесет и првиот',
];

/// "IV век" or "IV в.": the voice would spell the numeral out letter by letter.
final RegExp _romanCentury = RegExp(
  r'(?<![\p{L}])([IVXLC]+)\s*(век(?:от)?|в\.)',
  unicode: true,
);

int _roman(String numeral) {
  const values = {'I': 1, 'V': 5, 'X': 10, 'L': 50, 'C': 100};
  var total = 0;
  for (var i = 0; i < numeral.length; i++) {
    final value = values[numeral[i]]!;
    final next = i + 1 < numeral.length ? values[numeral[i + 1]]! : 0;
    total += value < next ? -value : value;
  }
  return total;
}

/// [text] as the voice should read it: verse and line numbers, references,
/// footnote marks and bracketed notes taken out, abbreviations written out,
/// line breaks and runs of spaces made single spaces. Paragraph breaks (a
/// blank line) are kept, for [splitForSpeech].
String normalizeForSpeech(String text) {
  var s = text
      .replaceAll('\r\n', '\n')
      .replaceAll(_tags, ' ')
      .replaceAll('­', '')
      .replaceAll(_leadingNumber, '')
      .replaceAll(_sourceNote, '')
      .replaceAll(_bracketedNumbers, '')
      .replaceAll(_squareNote, '')
      .replaceAll(_marks, ' ');
  s = s.replaceAllMapped(
    _saintAbbreviation,
    (m) => '${_saintWord(m[1]!, m[2]!)} ${m[2]}',
  );
  for (final (pattern, replacement) in _abbreviations) {
    s = s.replaceAll(pattern, replacement);
  }
  s = s.replaceAllMapped(_romanCentury, (m) {
    final n = _roman(m[1]!);
    if (n <= 0 || n >= _ordinals.length) return m[0]!;
    final abbreviated = m[2] == 'в.';
    return '${_ordinals[n]} век${abbreviated ? '.' : ''}';
  });
  // What is left of the brackets reads as part of the sentence.
  s = s.replaceAll(RegExp(r'[()\[\]]'), '');
  final paragraphs = s
      .split(RegExp(r'\n\s*\n'))
      .map(
        (p) =>
            p
                .replaceAll('\n', ' ')
                .replaceAll(_spaces, ' ')
                .replaceAllMapped(RegExp(r'\s+([,.;:!?…])'), (m) => m[1]!)
                .replaceAllMapped(RegExp(r'([,;:])\1+'), (m) => m[1]!)
                .trim(),
      )
      .where(
        (p) => p.isNotEmpty && RegExp(r'\p{L}|\d', unicode: true).hasMatch(p),
      );
  return paragraphs.join('\n\n');
}

/// A sentence ends at . ! ? or … when a capital, a quote or a dash follows.
final RegExp _sentenceEnd = RegExp(
  r'(?<=[.!?…])["“”»’]?\s+(?=[\p{Lu}„"«‘—–(\d])',
  unicode: true,
);

/// [text] normalized and cut into utterances: a paragraph at a time, each
/// paragraph into sentences, and a sentence longer than [maxLength] at its
/// commas. Nothing comes back for a text with nothing to say.
List<String> splitForSpeech(
  String text, {
  int maxLength = kMaxUtteranceLength,
}) {
  final out = <String>[];
  for (final paragraph in normalizeForSpeech(text).split('\n\n')) {
    for (final sentence in paragraph.split(_sentenceEnd)) {
      final trimmed = sentence.trim();
      if (trimmed.isEmpty) continue;
      out.addAll(_cutLong(trimmed, maxLength));
    }
  }
  return out;
}

/// [sentence] in pieces no longer than [maxLength] where it can be cut at a
/// comma, semicolon, colon or dash; a piece with nowhere to cut stays whole.
List<String> _cutLong(String sentence, int maxLength) {
  if (sentence.length <= maxLength) return [sentence];
  final parts = sentence.split(RegExp(r'(?<=[,;:])\s+|\s+(?=[—–]\s)'));
  final out = <String>[];
  var buffer = StringBuffer();
  for (final part in parts) {
    if (buffer.isNotEmpty && buffer.length + 1 + part.length > maxLength) {
      out.add(buffer.toString());
      buffer = StringBuffer();
    }
    if (buffer.isNotEmpty) buffer.write(' ');
    buffer.write(part);
  }
  if (buffer.isNotEmpty) out.add(buffer.toString());
  return out;
}

/// [text] as one utterance ending in a full stop, so the voice pauses before
/// what follows: for a title or a heading read before the text.
String spokenHeading(String text) {
  final normalized = normalizeForSpeech(text).replaceAll('\n\n', ' ').trim();
  if (normalized.isEmpty) return normalized;
  return RegExp(r'[.!?:;…]$').hasMatch(normalized)
      ? normalized
      : '$normalized.';
}

/// The books of the Bible as they are named aloud, by their number in the
/// bundled Bible: the epistles with "посланица", the books of the Old
/// Testament that come in several with "книга".
const Map<String, String> _spokenBooks = {
  '1 Царства': 'Прва книга Царства',
  '2 Царства': 'Втора книга Царства',
  '3 Царства': 'Трета книга Царства',
  '4 Царства': 'Четврта книга Царства',
  '1 Летописи': 'Прва книга Летописи',
  '2 Летописи': 'Втора книга Летописи',
  '1 Ездра': 'Прва книга Ездра',
  '2 Ездра': 'Втора книга Ездра',
  '3 Ездра': 'Трета книга Ездра',
  'Псалми': 'Псалм',
  '1 Макавејска': 'Прва книга Макавејска',
  '2 Макавејска': 'Втора книга Макавејска',
  '3 Макавејска': 'Трета книга Макавејска',
  'Матеј': 'Евангелие по Матеј',
  'Марко': 'Евангелие по Марко',
  'Лука': 'Евангелие по Лука',
  'Јован': 'Евангелие по Јован',
  'Дела': 'Дела на светите апостоли',
  'Римјаните': 'Посланица до Римјаните',
  '1 Коринтјаните': 'Прва посланица до Коринтјаните',
  '2 Коринтјаните': 'Втора посланица до Коринтјаните',
  'Галатјаните': 'Посланица до Галатјаните',
  'Ефесјаните': 'Посланица до Ефесјаните',
  'Филипјаните': 'Посланица до Филипјаните',
  'Колосјаните': 'Посланица до Колосјаните',
  '1 Солуњаните': 'Прва посланица до Солуњаните',
  '2 Солуњаните': 'Втора посланица до Солуњаните',
  '1 Тимотеј': 'Прва посланица до Тимотеј',
  '2 Тимотеј': 'Втора посланица до Тимотеј',
  'Тит': 'Посланица до Тит',
  'Филимон': 'Посланица до Филимон',
  'Евреите': 'Посланица до Евреите',
  'Јаков': 'Соборна посланица на апостол Јаков',
  '1 Петар': 'Прва соборна посланица на апостол Петар',
  '2 Петар': 'Втора соборна посланица на апостол Петар',
  '1 Јован': 'Прва соборна посланица на апостол Јован',
  '2 Јован': 'Втора соборна посланица на апостол Јован',
  '3 Јован': 'Трета соборна посланица на апостол Јован',
  'Јуда': 'Соборна посланица на апостол Јуда',
};

/// The books of one chapter, read by verse alone.
const Set<int> _oneChapterBooks = {315, 380, 640, 700, 710, 720};

/// A reference as it is said, in Macedonian: "Втора посланица до
/// Коринтјаните, глава 11, стихови 1 до 6". The book is named in full,
/// "глава" and "стихови … до …" are written out, and several stretches are
/// joined with "и". A reference that is not one stretch of one book (a
/// composite reading) is read as it is written.
String spokenReference(String? display) {
  if (display == null || display.trim().isEmpty) return '';
  final ref = BibleBookReference.parse(display);
  if (ref == null) {
    return normalizeForSpeech(
      BibleBookReference.localizeReference(display),
    ).replaceAll('\n\n', ' ').trim();
  }
  final name = BibleBookReference.localizeBookName(ref.book);
  final book = _spokenBooks[name] ?? name;
  // "Псалм 50", "Псалм 17, стихови 1 до 5".
  if (name == 'Псалми') {
    final psalms = <String>[];
    for (final c in ref.chapters) {
      final verses = ref.versesIn(c);
      psalms.add(
        verses == null || ref.ranges.every((r) => r.fromVerse == null)
            ? '$c'
            : '$c, ${_spokenVerses(ref.ranges.where((r) => r.chapter == c).toList())}',
      );
    }
    return '$book ${_joinWithAnd(psalms, separator: '; ')}';
  }
  final oneChapter = _oneChapterBooks.contains(ref.bookNumber);

  // Stretches within one chapter are said together: "глава 10, стихови 32 до
  // 33 и 37 до 38".
  final parts = <String>[];
  var i = 0;
  while (i < ref.ranges.length) {
    final r = ref.ranges[i];
    if (r.toChapter != r.chapter || r.fromVerse == null) {
      parts.add(_spokenAcrossChapters(r));
      i++;
      continue;
    }
    final same = <ScriptureRange>[];
    while (i < ref.ranges.length &&
        ref.ranges[i].chapter == r.chapter &&
        ref.ranges[i].toChapter == r.chapter &&
        ref.ranges[i].fromVerse != null) {
      same.add(ref.ranges[i]);
      i++;
    }
    final verses = _spokenVerses(same);
    parts.add(oneChapter ? verses : 'глава ${r.chapter}, $verses');
  }
  return '$book, ${_joinWithAnd(parts, separator: '; ')}';
}

/// "стихови 1 до 6", "стих 7", "стихови 7 и 9 до 12".
String _spokenVerses(List<ScriptureRange> ranges) {
  final items = <String>[];
  for (final x in ranges) {
    final to = x.toVerse;
    items.add(
      to == null || to == x.fromVerse
          ? '${x.fromVerse}'
          : '${x.fromVerse} до $to',
    );
  }
  final single =
      ranges.length == 1 &&
      (ranges.first.toVerse == null ||
          ranges.first.toVerse == ranges.first.fromVerse);
  return '${single ? 'стих' : 'стихови'} ${_joinWithAnd(items)}';
}

String _spokenAcrossChapters(ScriptureRange r) {
  if (r.toChapter == r.chapter && r.fromVerse == null) {
    return 'глава ${r.chapter}';
  }
  if (r.fromVerse == null && r.toVerse == null) {
    return 'глави ${r.chapter} до ${r.toChapter}';
  }
  final from =
      r.fromVerse == null
          ? 'глава ${r.chapter}'
          : 'глава ${r.chapter}, стих ${r.fromVerse}';
  final to =
      r.toVerse == null
          ? 'глава ${r.toChapter}'
          : 'глава ${r.toChapter}, стих ${r.toVerse}';
  return 'од $from до $to';
}

/// "а", "а и б", "а, б и в" (with [separator] between all but the last).
String _joinWithAnd(List<String> items, {String separator = ' и '}) {
  if (items.length < 2) return items.join();
  return '${items.sublist(0, items.length - 1).join(separator)} и ${items.last}';
}
