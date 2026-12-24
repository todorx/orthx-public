/// One stretch of a reading: from [chapter]:[fromVerse] to
/// [toChapter]:[toVerse]. A null verse means the whole chapter, from its
/// start or to its end.
class ScriptureRange {
  const ScriptureRange(
    this.chapter,
    this.fromVerse, {
    int? toChapter,
    this.toVerse,
  }) : toChapter = toChapter ?? chapter;

  final int chapter;
  final int? fromVerse;
  final int toChapter;
  final int? toVerse;

  bool includes(int chapter, int verse) {
    final afterStart =
        chapter > this.chapter ||
        (chapter == this.chapter && (fromVerse == null || verse >= fromVerse!));
    final beforeEnd =
        chapter < toChapter ||
        (chapter == toChapter && (toVerse == null || verse <= toVerse!));
    return afterStart && beforeEnd;
  }

  @override
  bool operator ==(Object other) =>
      other is ScriptureRange &&
      other.chapter == chapter &&
      other.fromVerse == fromVerse &&
      other.toChapter == toChapter &&
      other.toVerse == toVerse;

  @override
  int get hashCode => Object.hash(chapter, fromVerse, toChapter, toVerse);

  @override
  String toString() =>
      '$chapter:${fromVerse ?? ''}-$toChapter:${toVerse ?? ''}';
}

/// A reading resolved to a book of the Macedonian Bible and the verses in it.
class ScriptureReference {
  const ScriptureReference({
    required this.book,
    required this.bookNumber,
    required this.ranges,
  });

  /// The book as the reference names it, e.g. "Luke" or "Лука".
  final String book;

  /// The book in the bundled Bible, or null when it has no such book.
  final int? bookNumber;

  /// Never empty.
  final List<ScriptureRange> ranges;

  /// The chapter the reading starts in.
  int get chapter => ranges.first.chapter;

  /// The verse the reading starts at; null when it starts with a whole
  /// chapter.
  int? get firstVerse => ranges.first.fromVerse;

  /// Every chapter the reading touches, in order.
  List<int> get chapters => [
    for (final c in {
      for (final r in ranges)
        for (var c = r.chapter; c <= r.toChapter; c++) c,
    })
      c,
  ];

  /// Whether [verse] of [chapter] is part of the reading.
  bool includes(int chapter, int verse) =>
      ranges.any((r) => r.includes(chapter, verse));

  /// The verse numbers read from [chapter], or null when the whole chapter
  /// is read.
  Set<int>? versesIn(int chapter, {int lastVerse = 200}) {
    final touching = ranges.where(
      (r) => r.chapter <= chapter && chapter <= r.toChapter,
    );
    if (touching.any(
      (r) =>
          (r.chapter < chapter || r.fromVerse == null) &&
          (r.toChapter > chapter || r.toVerse == null),
    )) {
      return null;
    }
    return {
      for (var v = 1; v <= lastVerse; v++)
        if (includes(chapter, v)) v,
    };
  }
}

/// Resolves the lectionary's English book names to the Macedonian Bible
/// database, and is the one place a reading's reference is parsed.
class BibleBookReference {
  const BibleBookReference._();

  static const List<({int number, String macedonianName, List<String> aliases})>
  _books = [
    (
      number: 10,
      macedonianName: 'Битие',
      aliases: ['genesis', 'gen', 'bit', 'битие', 'бит'],
    ),
    (
      number: 20,
      macedonianName: 'Исход',
      aliases: ['exodus', 'ex', 'exod', 'isx', 'исход', 'исх'],
    ),
    (
      number: 30,
      macedonianName: 'Левит',
      aliases: ['leviticus', 'lev', 'левит', 'лев'],
    ),
    (
      number: 40,
      macedonianName: 'Броеви',
      aliases: ['numbers', 'num', 'bro', 'броеви', 'бро'],
    ),
    (
      number: 50,
      macedonianName: 'Второзаконие',
      aliases: ['deuteronomy', 'deut', 'vtor', 'второзаконие', 'втор'],
    ),
    (
      number: 60,
      macedonianName: 'Исус Навин',
      aliases: ['joshua', 'josh', 'nav', 'исус навин', 'нав'],
    ),
    (
      number: 70,
      macedonianName: 'Судии',
      aliases: ['judges', 'judg', 'sud', 'судии', 'суд'],
    ),
    (number: 80, macedonianName: 'Рута', aliases: ['ruth', 'рут', 'рута']),
    (
      number: 90,
      macedonianName: '1 Царства',
      aliases: [
        '1 samuel',
        '1 sam',
        '1 kingdoms',
        '1 kingdom',
        '1 царства',
        '1 цар',
        '1цар',
      ],
    ),
    (
      number: 100,
      macedonianName: '2 Царства',
      aliases: [
        '2 samuel',
        '2 sam',
        '2 kingdoms',
        '2 kingdom',
        '2 царства',
        '2 цар',
        '2цар',
      ],
    ),
    (
      number: 110,
      macedonianName: '3 Царства',
      aliases: [
        '1 kings',
        '1 king',
        '1 ki',
        '3 kings',
        '3 kingdoms',
        '3 царства',
        '3 цар',
        '3цар',
      ],
    ),
    (
      number: 120,
      macedonianName: '4 Царства',
      aliases: [
        '2 kings',
        '2 king',
        '2 ki',
        '4 kings',
        '4 kingdoms',
        '4 царства',
        '4 цар',
        '4цар',
      ],
    ),
    (
      number: 130,
      macedonianName: '1 Летописи',
      aliases: ['1 chronicles', '1 chron', '1 летописи', '1 лет', '1лет'],
    ),
    (
      number: 140,
      macedonianName: '2 Летописи',
      aliases: ['2 chronicles', '2 chron', '2 летописи', '2 лет', '2лет'],
    ),
    (
      number: 150,
      macedonianName: '1 Ездра',
      aliases: [
        'ezra',
        'ezr',
        '1 ezra',
        '1 esdras',
        '1 ездра',
        '1 езд',
        '1езд',
      ],
    ),
    (
      number: 165,
      macedonianName: '2 Ездра',
      aliases: ['2 ezra', '2 esdras', '2 ездра', '2 езд', '2езд'],
    ),
    (
      number: 468,
      macedonianName: '3 Ездра',
      aliases: ['3 ezra', '3 esdras', '3 ездра', '3 езд', '3езд'],
    ),
    (
      number: 160,
      macedonianName: 'Неемија',
      aliases: ['nehemiah', 'neh', 'неемија', 'неем'],
    ),
    (
      number: 170,
      macedonianName: 'Товит',
      aliases: ['tobit', 'tob', 'товит', 'тов'],
    ),
    (
      number: 180,
      macedonianName: 'Јудита',
      aliases: ['judith', 'jdt', 'јудита', 'јдт'],
    ),
    (
      number: 192,
      macedonianName: 'Естира',
      aliases: ['esther', 'esth', 'естира', 'ест'],
    ),
    (number: 220, macedonianName: 'Јов', aliases: ['job', 'јов']),
    (
      number: 230,
      macedonianName: 'Псалми',
      aliases: ['psalms', 'psalm', 'ps', 'псалми', 'пс'],
    ),
    (
      number: 240,
      macedonianName: 'Изреки',
      aliases: ['proverbs', 'prov', 'изреки', 'изрек'],
    ),
    (
      number: 250,
      macedonianName: 'Проповедник',
      aliases: ['ecclesiastes', 'eccl', 'проповедник', 'проп'],
    ),
    (
      number: 260,
      macedonianName: 'Песна над песните',
      aliases: [
        'song of solomon',
        'song of songs',
        'song',
        'песна над песните',
        'песн',
      ],
    ),
    (
      number: 270,
      macedonianName: 'Мудрост Соломонова',
      aliases: ['wisdom', 'wisdom of solomon', 'мудрост соломонова', 'мудр'],
    ),
    (
      number: 280,
      macedonianName: 'Сирахова',
      aliases: ['sirach', 'ecclesiasticus', 'сирах', 'сирахова', 'сир'],
    ),
    (
      number: 290,
      macedonianName: 'Исаија',
      aliases: ['isaiah', 'isa', 'is', 'исаија', 'иса'],
    ),
    (
      number: 300,
      macedonianName: 'Еремија',
      aliases: ['jeremiah', 'jer', 'еремија', 'ерем'],
    ),
    (
      number: 310,
      macedonianName: 'Плачот',
      aliases: ['lamentations', 'lam', 'плачот', 'плач', 'плачот на еремија'],
    ),
    (
      number: 315,
      macedonianName: 'Послание на Еремија',
      aliases: [
        'letter of jeremiah',
        'epistle of jeremiah',
        'poslanie na eremija',
        'послание на еремија',
        'посл',
      ],
    ),
    (number: 320, macedonianName: 'Варух', aliases: ['baruch', 'варух', 'вар']),
    (
      number: 330,
      macedonianName: 'Езекил',
      aliases: ['ezekiel', 'ezek', 'езекил', 'езек'],
    ),
    (
      number: 341,
      macedonianName: 'Даниил',
      aliases: ['daniel', 'dan', 'даниил', 'дан'],
    ),
    (
      number: 350,
      macedonianName: 'Осија',
      aliases: ['hosea', 'hos', 'осија', 'ос'],
    ),
    (number: 360, macedonianName: 'Јоил', aliases: ['joel', 'јоил']),
    (number: 370, macedonianName: 'Амос', aliases: ['amos', 'амос', 'ам']),
    (
      number: 380,
      macedonianName: 'Авдиј',
      aliases: ['obadiah', 'obad', 'авдиј', 'авд'],
    ),
    (number: 390, macedonianName: 'Јона', aliases: ['jonah', 'jon', 'јона']),
    (
      number: 400,
      macedonianName: 'Михеј',
      aliases: ['micah', 'mic', 'михеј', 'мих'],
    ),
    (number: 410, macedonianName: 'Наум', aliases: ['nahum', 'наум']),
    (
      number: 420,
      macedonianName: 'Авакум',
      aliases: ['habakkuk', 'hab', 'авакум', 'авак'],
    ),
    (
      number: 430,
      macedonianName: 'Софонија',
      aliases: ['zephaniah', 'zeph', 'софонија', 'соф'],
    ),
    (number: 440, macedonianName: 'Агеј', aliases: ['haggai', 'агеј']),
    (
      number: 450,
      macedonianName: 'Захарија',
      aliases: ['zechariah', 'zech', 'захарија', 'зах'],
    ),
    (
      number: 460,
      macedonianName: 'Малахија',
      aliases: ['malachi', 'малaхија', 'малахија', 'мал'],
    ),
    (
      number: 462,
      macedonianName: '1 Макавејска',
      aliases: [
        '1 maccabees',
        '1 maccabee',
        '1 mac',
        '1 макавејска',
        '1 мак',
        '1мак',
      ],
    ),
    (
      number: 464,
      macedonianName: '2 Макавејска',
      aliases: [
        '2 maccabees',
        '2 maccabee',
        '2 mac',
        '2 макавејска',
        '2 мак',
        '2мак',
      ],
    ),
    (
      number: 466,
      macedonianName: '3 Макавејска',
      aliases: [
        '3 maccabees',
        '3 maccabee',
        '3 mac',
        '3 макавејска',
        '3 мак',
        '3мак',
      ],
    ),
    (
      number: 470,
      macedonianName: 'Матеј',
      aliases: ['matthew', 'matt', 'mt', 'матеј', 'евангелие според матеј'],
    ),
    (
      number: 480,
      macedonianName: 'Марко',
      aliases: ['mark', 'mr', 'mk', 'марко', 'евангелие според марко'],
    ),
    (
      number: 490,
      macedonianName: 'Лука',
      aliases: ['luke', 'luk', 'lk', 'лука', 'евангелие според лука'],
    ),
    (
      number: 500,
      macedonianName: 'Јован',
      aliases: ['john', 'joh', 'jn', 'јован', 'евангелие според јован'],
    ),
    (
      number: 510,
      macedonianName: 'Дела',
      aliases: ['acts', 'act', 'дела', 'дела апостолски'],
    ),
    (
      number: 520,
      macedonianName: 'Римјаните',
      aliases: ['romans', 'rom', 'римјаните', 'рим'],
    ),
    (
      number: 530,
      macedonianName: '1 Коринтјаните',
      aliases: ['1 corinthians', '1 cor', '1 коринтјаните', '1 кор', '1кор'],
    ),
    (
      number: 540,
      macedonianName: '2 Коринтјаните',
      aliases: ['2 corinthians', '2 cor', '2 коринтјаните', '2 кор', '2кор'],
    ),
    (
      number: 550,
      macedonianName: 'Галатјаните',
      aliases: ['galatians', 'gal', 'галатјаните', 'гал'],
    ),
    (
      number: 560,
      macedonianName: 'Ефесјаните',
      aliases: ['ephesians', 'eph', 'ефесјаните', 'еф'],
    ),
    (
      number: 570,
      macedonianName: 'Филипјаните',
      aliases: ['philippians', 'phil', 'flp', 'филипјаните', 'флп'],
    ),
    (
      number: 580,
      macedonianName: 'Колосјаните',
      aliases: ['colossians', 'col', 'колосјаните', 'кол'],
    ),
    (
      number: 590,
      macedonianName: '1 Солуњаните',
      aliases: [
        '1 thessalonians',
        '1 thess',
        '1 thessalonikians',
        '1 sol',
        '1 солуњаните',
        '1 сол',
        '1сол',
      ],
    ),
    (
      number: 600,
      macedonianName: '2 Солуњаните',
      aliases: [
        '2 thessalonians',
        '2 thess',
        '2 thessalonikians',
        '2 sol',
        '2 солуњаните',
        '2 сол',
        '2сол',
      ],
    ),
    (
      number: 610,
      macedonianName: '1 Тимотеј',
      aliases: ['1 timothy', '1 tim', '1 тимотеј', '1 тим', '1тим'],
    ),
    (
      number: 620,
      macedonianName: '2 Тимотеј',
      aliases: ['2 timothy', '2 tim', '2 тимотеј', '2 тим', '2тим'],
    ),
    (number: 630, macedonianName: 'Тит', aliases: ['titus', 'tit', 'тит']),
    (
      number: 640,
      macedonianName: 'Филимон',
      aliases: ['philemon', 'philem', 'phlm', 'филимон', 'флм'],
    ),
    (
      number: 650,
      macedonianName: 'Евреите',
      aliases: ['hebrews', 'heb', 'евреите', 'евр'],
    ),
    (
      number: 660,
      macedonianName: 'Јаков',
      aliases: ['james', 'jas', 'jak', 'јаков', 'јак'],
    ),
    (
      number: 670,
      macedonianName: '1 Петар',
      aliases: ['1 peter', '1 pet', '1 петар', '1 пет', '1пет'],
    ),
    (
      number: 680,
      macedonianName: '2 Петар',
      aliases: ['2 peter', '2 pet', '2 петар', '2 пет', '2пет'],
    ),
    (
      number: 690,
      macedonianName: '1 Јован',
      aliases: ['1 john', '1 jn', '1 јован', '1 јн', '1јн'],
    ),
    (
      number: 700,
      macedonianName: '2 Јован',
      aliases: ['2 john', '2 jn', '2 јован', '2 јн', '2јн'],
    ),
    (
      number: 710,
      macedonianName: '3 Јован',
      aliases: ['3 john', '3 jn', '3 јован', '3 јн', '3јн'],
    ),
    (
      number: 720,
      macedonianName: 'Јуда',
      aliases: ['jude', 'jud', 'јуда', 'јуд'],
    ),
    (
      number: 730,
      macedonianName: 'Откровение',
      aliases: [
        'revelation',
        'rev',
        'apocalypse',
        'otkr',
        'откровение',
        'откр',
      ],
    ),
  ];

  static final Map<String, int> _byAlias = () {
    final map = <String, int>{};
    for (final book in _books) {
      for (final alias in [...book.aliases, book.macedonianName]) {
        map[_normalize(alias)] = book.number;
      }
    }
    return map;
  }();

  static int? bookNumber(String bookName) => _byAlias[_normalize(bookName)];

  /// Books of a single chapter, cited by verse alone: "Jude 1-10".
  static const Set<int> _singleChapterBooks = {315, 380, 640, 700, 710, 720};

  static String localizeBookName(String bookName) {
    final number = _byAlias[_normalize(bookName)];
    if (number != null) {
      final match = _books.where((b) => b.number == number);
      if (match.isNotEmpty) return match.first.macedonianName;
    }
    return bookName.trim();
  }

  /// A reading the lectionary compiles from several places ("Composite 15 -
  /// Exodus 33.11-23; 34.4-6, 8"). Its text is a paraphrase stitched from
  /// them, so it cannot be shown as one passage of the Bible.
  static bool isComposite(String? display) =>
      display != null && _composite.hasMatch(_strip(display));

  static final RegExp _composite = RegExp(r'^Composite\s+\d+\s*-\s*');

  /// Zero-width spaces lead some of the lectionary's references.
  static String _strip(String value) =>
      value.replaceAll('​', '').replaceAll('﻿', '').trim();

  /// A trailing note the parser skips: "(LXX)", "(-2.1 LXX)".
  static final RegExp _trailingNote = RegExp(r'\s*\(([^()]*LXX[^()]*)\)\s*$');

  /// "Jeremiah (Baruch 3.35-4.4)": read from the book in brackets.
  static final RegExp _bookInBrackets = RegExp(
    r'^[^\d()]+\(([^()]+\d[^()]*)\)$',
  );

  /// "3[1] Kings", "3 [1] Kings": the Slavonic number, then the Western one.
  static final RegExp _westernNumber = RegExp(r'\s*\[\d+\]\s*');

  static final RegExp _bookAndSpec = RegExp(r'^(.+?)\s+(\d[\d\s.,:;\-–]*)$');

  /// Splits [display] into the book it names and the rest, with the
  /// lectionary's notes and bracketed numbers taken out. Null when it is not
  /// a reference to one book.
  static (String, String, String?)? _split(String display) {
    var clean = _strip(display);
    if (clean.isEmpty || _composite.hasMatch(clean)) return null;
    String? note;
    final noteMatch = _trailingNote.firstMatch(clean);
    if (noteMatch != null) {
      note = noteMatch.group(1)!.trim();
      clean = clean.substring(0, noteMatch.start).trim();
    }
    final inBrackets = _bookInBrackets.firstMatch(clean);
    if (inBrackets != null) clean = inBrackets.group(1)!.trim();
    clean = clean
        .replaceAll(_westernNumber, ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    final match = _bookAndSpec.firstMatch(clean);
    if (match == null) return null;
    return (match.group(1)!.trim(), match.group(2)!.trim(), note);
  }

  /// Parses a reference such as "Luke 22.39-42, 45-23.1", "Hebrews
  /// 12.28-13.8", "Матеј 10:32-33, 37-38; 19:27-30", "Jude 1-10" or "Псалми
  /// 50" into its book and the verses read. Null for anything that is not a
  /// reference to a single book, a composite reading among them.
  static ScriptureReference? parse(String display) {
    final split = _split(display);
    if (split == null) return null;
    final (book, spec, _) = split;
    final number = bookNumber(book);
    final singleChapter = _singleChapterBooks.contains(number);
    final ranges = <ScriptureRange>[];

    (int, int?)? point(String text, int? chapter) {
      final parts = text.split(RegExp(r'[.:]'));
      if (parts.length == 2) {
        final c = int.tryParse(parts[0].trim());
        final v = int.tryParse(parts[1].trim());
        return c == null || v == null ? null : (c, v);
      }
      final n = int.tryParse(text.trim());
      if (n == null) return null;
      // A bare number is a verse once a chapter is known, else a chapter.
      return chapter == null ? (n, null) : (chapter, n);
    }

    for (final group in spec.split(';')) {
      int? chapter;
      if (singleChapter && !group.contains(RegExp(r'[.:]'))) {
        // "Jude 1" is the whole book; "Jude 1-10" its first ten verses.
        if (group.trim() == '1') {
          ranges.add(const ScriptureRange(1, null));
          continue;
        }
        chapter = 1;
      }
      for (final part in group.split(',')) {
        if (part.trim().isEmpty) continue;
        final ends = part.split(RegExp(r'[-–]'));
        if (ends.length > 2) return null;
        final start = point(ends[0], chapter);
        if (start == null) return null;
        final (startChapter, startVerse) = start;
        if (ends.length == 1) {
          ranges.add(
            ScriptureRange(startChapter, startVerse, toVerse: startVerse),
          );
          if (startVerse != null) chapter = startChapter;
          continue;
        }
        final end = point(ends[1], startVerse == null ? null : startChapter);
        if (end == null) return null;
        final (endChapter, endVerse) = end;
        if (endChapter < startChapter) return null;
        ranges.add(
          ScriptureRange(
            startChapter,
            startVerse,
            toChapter: endChapter,
            toVerse: endVerse,
          ),
        );
        if (endVerse != null) chapter = endChapter;
      }
    }
    if (ranges.isEmpty) return null;
    return ScriptureReference(book: book, bookNumber: number, ranges: ranges);
  }

  /// [display] with the book in Macedonian and verses after a colon, as
  /// Macedonian Bibles cite them: "Лука 6:31-36". A composite reading is
  /// labelled as one, with each of its books in Macedonian.
  static String localizeReference(String? display) {
    if (display == null || display.trim().isEmpty) return '';
    final clean = _strip(display);
    final composite = _composite.firstMatch(clean);
    if (composite != null) {
      final parts = clean.substring(composite.end).split(';').map((part) {
        final split = _split(part);
        if (split == null) return part.trim().replaceAll('.', ':');
        final (book, spec, _) = split;
        return '${localizeBookName(book)} ${spec.replaceAll('.', ':')}';
      });
      return '$compositeLabel: ${parts.join('; ')}';
    }
    final split = _split(clean);
    if (split == null) return localizeBookName(clean);
    final (book, rawSpec, note) = split;
    var spec = rawSpec.replaceAll('.', ':');
    // "Јуда 1:1-10", so the chapter is there to be read back.
    if (_singleChapterBooks.contains(bookNumber(book)) &&
        !spec.contains(':') &&
        spec != '1') {
      spec = '1:$spec';
    }
    final suffix = note == null ? '' : ' (${note.replaceAll('.', ':')})';
    return '${localizeBookName(book)} $spec$suffix';
  }

  /// What a composite reading is called on screen.
  static const String compositeLabel = 'Составно читање';

  static String _normalize(String value) =>
      value
          .toLowerCase()
          .replaceAll(RegExp(r'[.]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
}
