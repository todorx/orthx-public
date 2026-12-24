import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/services/notification_service.dart';

void main() {
  setUpAll(() => initializeDateFormatting('mk'));

  test('an ordinary Thursday is not a fast day', () {
    // St Sergius of Radonezh: the lectionary marks fish, wine and oil
    // allowed, which the notification used to report as the day's fast.
    expect(
      NotificationService.fastingLineFor(DateTime(2026, 10, 8)),
      'Нема пост',
    );
  });

  test('an ordinary Wednesday or Friday is the weekly fast, with fish', () {
    expect(
      NotificationService.fastingLineFor(DateTime(2026, 10, 7)),
      'Пост со риба · Неделен Пост (Среда/Петок)',
    );
    expect(
      NotificationService.fastingLineFor(DateTime(2026, 10, 9)),
      'Пост со риба · Неделен Пост (Среда/Петок)',
    );
  });

  test('Wednesday and Friday in the long fasts keep their own rule', () {
    // Wednesday of the Apostles' fast, and of the Nativity fast.
    expect(
      NotificationService.fastingLineFor(DateTime(2026, 6, 17)),
      startsWith('Строг Пост'),
    );
    expect(
      NotificationService.fastingLineFor(DateTime(2026, 12, 2)),
      startsWith('Строг Пост'),
    );
  });
}
