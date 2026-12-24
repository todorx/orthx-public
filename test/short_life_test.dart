import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/screens/calendar/saint_dialog.dart';

void main() {
  test('a line or two is a short life; a life of paragraphs is not', () {
    expect(isShortLife(null), isFalse);
    expect(isShortLife('Види 6 мај.'), isTrue);
    expect(isShortLife('Роден во Кесарија. Се упокои во мир.'), isTrue);
    expect(isShortLife('${'Збор ' * 50}.'), isFalse);
    expect(isShortLife('Краток.\n\nУште еден пасус.'), isFalse);
  });
}
