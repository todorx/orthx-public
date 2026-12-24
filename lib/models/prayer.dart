/// Models for the prayer book.
library;

class Prayer {
  const Prayer({
    required this.id,
    required this.title,
    required this.macedonianText,
    required this.category,
    required this.description,
  });

  final String id;
  final String title;
  final String macedonianText;
  final String category;
  final String description;
}
