import '../models/prayer.dart';

/// Prayer book data: placeholders only. The real prayer texts are not part of
/// the public source; see docs/OPEN_SOURCE.md.
class PrayersData {
  static const List<String> categories = [
    'Основни молитви',
    'Утрински молитви',
    'Вечерни молитви',
    'Секојдневни молитви',
  ];

  static const List<Prayer> prayersList = [
    Prayer(
      id: 'placeholder_basic',
      title: 'Placeholder prayer',
      category: 'Основни молитви',
      description: 'Placeholder.',
      macedonianText: 'Placeholder text. The prayer texts are not published '
          'with the source code.',
    ),
    Prayer(
      id: 'placeholder_morning',
      title: 'Placeholder morning prayer',
      category: 'Утрински молитви',
      description: 'Placeholder.',
      macedonianText: 'Placeholder text.',
    ),
    Prayer(
      id: 'placeholder_evening',
      title: 'Placeholder evening prayer',
      category: 'Вечерни молитви',
      description: 'Placeholder.',
      macedonianText: 'Placeholder text.',
    ),
    Prayer(
      id: 'placeholder_daily',
      title: 'Placeholder daily prayer',
      category: 'Секојдневни молитви',
      description: 'Placeholder.',
      macedonianText: 'Placeholder text.',
    ),
  ];
}
