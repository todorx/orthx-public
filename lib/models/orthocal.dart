/// Models mirroring the orthocal.info API response shape. Populated entirely
/// by the bundled offline engine; the app makes no calls to that API.
library;

class OrthocalVerse {
  const OrthocalVerse({
    this.book,
    this.chapter,
    this.verse,
    this.content,
    this.paragraphStart,
  });

  final String? book;
  final int? chapter;
  final int? verse;
  final String? content;
  final bool? paragraphStart;

  factory OrthocalVerse.fromJson(Map<String, dynamic> json) {
    return OrthocalVerse(
      book: json['book'] as String?,
      chapter: json['chapter'] as int?,
      verse: json['verse'] as int?,
      content: json['content'] as String?,
      paragraphStart: json['paragraph_start'] as bool?,
    );
  }
}

class OrthocalReading {
  const OrthocalReading({
    this.source,
    this.book,
    this.description,
    this.display,
    this.shortDisplay,
    this.passage,
  });

  final String? source;
  final String? book;
  final String? description;
  final String? display;
  final String? shortDisplay;
  final List<OrthocalVerse>? passage;

  factory OrthocalReading.fromJson(Map<String, dynamic> json) {
    return OrthocalReading(
      source: json['source'] as String?,
      book: json['book'] as String?,
      description: json['description'] as String?,
      display: json['display'] as String?,
      shortDisplay: json['short_display'] as String?,
      passage:
          (json['passage'] as List?)
              ?.map((e) => OrthocalVerse.fromJson(e as Map<String, dynamic>))
              .toList(),
    );
  }
}

class OrthocalDay {
  const OrthocalDay({
    required this.year,
    required this.month,
    required this.day,
    required this.weekday,
    this.tone,
    this.pentecostWeek,
    this.titles,
    this.feasts,
    this.summaryTitle,
    this.feastLevel,
    this.feastLevelDescription,
    this.fastLevel,
    this.fastLevelDesc,
    this.fastException,
    this.fastExceptionDesc,
    this.saints,
    this.readings,
    this.abbreviatedReadingIndices,
  });

  final int year;
  final int month;
  final int day;
  final int weekday;
  final int? tone;

  /// Which Sunday after Pentecost this is, or on a weekday which week, the
  /// week taking the number of the Sunday that ends it. Null outside the
  /// season, from Pascha to Pentecost and from the Publican and Pharisee on.
  final int? pentecostWeek;
  final List<String>? titles;

  /// The day's feasts, which the lectionary keeps apart from [titles] and
  /// [saints]. Names are English as the lectionary spells them; the app runs
  /// them through `MkFeastNames` before showing them.
  final List<String>? feasts;
  final String? summaryTitle;
  final int? feastLevel;
  final String? feastLevelDescription;
  final int? fastLevel;
  final String? fastLevelDesc;
  final int? fastException;
  final String? fastExceptionDesc;
  final List<String>? saints;
  final List<OrthocalReading>? readings;

  /// Indices into [readings] giving the abbreviated liturgy path.
  final List<int>? abbreviatedReadingIndices;

  factory OrthocalDay.fromJson(Map<String, dynamic> json) {
    return OrthocalDay(
      year: json['year'] as int? ?? 0,
      month: json['month'] as int? ?? 0,
      day: json['day'] as int? ?? 0,
      weekday: json['weekday'] as int? ?? 0,
      tone: json['tone'] as int?,
      titles: (json['titles'] as List?)?.map((e) => e as String).toList(),
      feasts: (json['feasts'] as List?)?.map((e) => e as String).toList(),
      summaryTitle: json['summary_title'] as String?,
      feastLevel: json['feast_level'] as int?,
      feastLevelDescription: json['feast_level_description'] as String?,
      fastLevel: json['fast_level'] as int?,
      fastLevelDesc: json['fast_level_desc'] as String?,
      fastException: json['fast_exception'] as int?,
      fastExceptionDesc: json['fast_exception_desc'] as String?,
      saints: (json['saints'] as List?)?.map((e) => e as String).toList(),
      readings:
          (json['readings'] as List?)
              ?.map((e) => OrthocalReading.fromJson(e as Map<String, dynamic>))
              .toList(),
      abbreviatedReadingIndices:
          (json['abbreviated_reading_indices'] as List?)
              ?.map((e) => e as int)
              .toList(),
    );
  }
}
