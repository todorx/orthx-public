import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/screens/saints_screen.dart';

/// Searching "Илија" must put the saints whose name is Илија above those that
/// only contain the letters, like Василија (вас-илија).
void main() {
  test('a word that starts with the query counts', () {
    expect(startsAWord('свети илија', 'илија'), isTrue);
    expect(startsAWord('илија', 'илија'), isTrue);
    expect(startsAWord('славен пророк илија, преп. иларион', 'ила'), isTrue);
  });

  test('letters inside a word do not', () {
    expect(startsAWord('света василија', 'илија'), isFalse);
    expect(startsAWord('', 'илија'), isFalse);
  });

  test(
    'a later word that starts with the query counts after an earlier miss',
    () {
      expect(startsAWord('василија и илија', 'илија'), isTrue);
    },
  );
}
