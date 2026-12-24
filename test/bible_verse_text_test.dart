import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/data/bible_repository.dart';

void main() {
  test('a footnote taken out before punctuation leaves the punctuation', () {
    // replaceAll wrote a literal "$1" here before.
    expect(
      BibleRepository.cleanVerseText(
        'И рече Бог<f>[1]</f>, нека биде светлина .',
      ),
      'И рече Бог, нека биде светлина.',
    );
  });
}
