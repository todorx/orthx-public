/// Daily calendar models.
library;

enum FastType {
  strictFast(
    'Строг Пост',
    'Се пости на вода - без употреба на масло, вино, риба или месни/млечни производи.',
  ),
  oilFast(
    'Пост со масло',
    'Дозволена е употреба на масло и вино, но без риба, месо или млечни производи.',
  ),
  fishFast(
    'Пост со риба',
    'Дозволена е риба, масло и вино, но без месо, млечни производи и јајца.',
  ),
  dairyFast(
    'Бел Пост (Сиропусна)',
    'Дозволена е употреба на млечни производи, јајца и риба, но без месо.',
  ),
  noFast('Нема пост', 'Мрсен ден. Дозволена е секаква храна.');

  const FastType(this.displayName, this.description);

  final String displayName;
  final String description;
}

class DailyCalendarState {
  const DailyCalendarState({
    required this.churchDate, // e.g. "28 Јуни (Стар стил)"
    required this.fastType,
    required this.fastName, // e.g. "Петровденски Пост"
    this.feastName, // Major holiday if any, e.g. "Собор на 12-те Апостоли"
  });

  final String churchDate;
  final FastType fastType;
  final String fastName;
  final String? feastName;
}
