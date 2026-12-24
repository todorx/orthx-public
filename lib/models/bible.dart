/// Models for the Bible database.
library;

class Book {
  const Book({
    required this.bookNumber,
    required this.shortName,
    required this.longName,
    required this.bookColor,
    required this.sortingOrder,
  });

  final int bookNumber;
  final String shortName;
  final String longName;
  final String bookColor;
  final int sortingOrder;

  factory Book.fromMap(Map<String, Object?> map) {
    return Book(
      bookNumber: map['book_number'] as int? ?? 0,
      shortName: map['short_name'] as String? ?? '',
      longName: map['long_name'] as String? ?? '',
      bookColor: map['book_color'] as String? ?? '',
      sortingOrder: map['sorting_order'] as int? ?? 0,
    );
  }
}

class Verse {
  const Verse({
    required this.bookNumber,
    required this.chapter,
    required this.verse,
    required this.text,
  });

  final int bookNumber;
  final int chapter;
  final int verse;
  final String text;

  factory Verse.fromMap(Map<String, Object?> map) {
    return Verse(
      bookNumber: map['book_number'] as int? ?? 0,
      chapter: map['chapter'] as int? ?? 0,
      verse: map['verse'] as int? ?? 0,
      text: map['text'] as String? ?? '',
    );
  }
}

class Story {
  const Story({
    required this.bookNumber,
    required this.chapter,
    required this.verse,
    required this.orderIfSeveral,
    required this.title,
  });

  final int bookNumber;
  final int chapter;
  final int verse;
  final int orderIfSeveral;
  final String title;

  factory Story.fromMap(Map<String, Object?> map) {
    return Story(
      bookNumber: map['book_number'] as int? ?? 0,
      chapter: map['chapter'] as int? ?? 0,
      verse: map['verse'] as int? ?? 0,
      orderIfSeveral: map['order_if_several'] as int? ?? 0,
      title: map['title'] as String? ?? '',
    );
  }
}
