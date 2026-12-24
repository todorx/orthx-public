import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/data/saint_repository.dart';
import 'package:pravoslaven/screens/saints_screen.dart';

void main() {
  setUpAll(() => initializeDateFormatting('mk'));

  test('Latin spellings of Macedonian read as Cyrillic', () {
    expect(latinToCyrillic('sveti kliment'), 'свети климент');
    expect(latinToCyrillic('gjorgji'), 'ѓорѓи');
    expect(latinToCyrillic('Kjiril'), 'ќирил');
    expect(latinToCyrillic('džon dzvezda'), 'џон ѕвезда');
    expect(latinToCyrillic('Naum'), 'наум');
    // Cyrillic passes through.
    expect(latinToCyrillic('климент'), 'климент');
  });

  test('a feast shows the civil date and the old-style one', () {
    expect(feastLabel(7, 27), 'Спомен: 9 август (27 јули по стар стил)');
    // Christmas, 25 December by the Julian reckoning, falls in the civil new year.
    expect(feastLabel(12, 25), 'Спомен: 7 јануари (25 декември по стар стил)');
  });

  test('names sort by the Macedonian alphabet, numbers last', () {
    final names = ['Шишман', '120 Маченици', 'Ѓорѓи', 'Ана', 'Јован', 'Ѕвезда']
      ..sort((a, b) => macedonianSortKey(a).compareTo(macedonianSortKey(b)));
    expect(names, [
      'Ана',
      'Ѓорѓи',
      'Ѕвезда',
      'Јован',
      'Шишман',
      '120 Маченици',
    ]);
  });
}
