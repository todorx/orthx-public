/// Monasteries and churches on the holy-sites map.
///
/// Names and coordinates come from Wikidata (CC0). Only the Orthodox ones are
/// listed, and only well-known ones: the full Wikidata set runs to thousands of
/// village churches. Nothing is said beyond name and place, so the map makes no
/// claim about a founding date or a dedication it cannot stand behind.
library;

enum HolySiteKind { monastery, church }

class HolySite {
  const HolySite(this.name, this.place, this.kind, this.lat, this.lon);

  final String name;
  final String place;
  final HolySiteKind kind;
  final double lat;
  final double lon;
}

const List<HolySite> holySites = [
  // Monasteries.
  HolySite(
    'Манастир „Св. Наум“',
    'Охрид',
    HolySiteKind.monastery,
    40.9139,
    20.7405,
  ),
  HolySite(
    'Бигорски манастир',
    'Ростуше',
    HolySiteKind.monastery,
    41.6219,
    20.6117,
  ),
  HolySite(
    'Манастир „Св. Пантелејмон“',
    'Горно Нерези',
    HolySiteKind.monastery,
    41.9770,
    21.3740,
  ),
  HolySite(
    'Марков манастир',
    'Маркова Сушица',
    HolySiteKind.monastery,
    41.8992,
    21.4094,
  ),
  HolySite(
    'Осоговски манастир',
    'Крива Паланка',
    HolySiteKind.monastery,
    42.2086,
    22.3622,
  ),
  HolySite(
    'Лешочки манастир',
    'Лешок',
    HolySiteKind.monastery,
    42.0668,
    21.0278,
  ),
  HolySite(
    'Лесновски манастир',
    'Лесново',
    HolySiteKind.monastery,
    42.0133,
    22.2283,
  ),
  HolySite(
    'Манастир Трескавец',
    'Прилеп',
    HolySiteKind.monastery,
    41.4040,
    21.5383,
  ),
  HolySite(
    'Матејчки манастир',
    'Матејче',
    HolySiteKind.monastery,
    42.1089,
    21.5531,
  ),
  HolySite(
    'Вељушки манастир',
    'Вељуша',
    HolySiteKind.monastery,
    41.4744,
    22.5650,
  ),
  HolySite(
    'Манастир „Св. Андреја“',
    'Матка',
    HolySiteKind.monastery,
    41.9506,
    21.2989,
  ),
  HolySite(
    'Манастир „Успение на Пресвета Богородица“',
    'Матка',
    HolySiteKind.monastery,
    41.9619,
    21.2961,
  ),
  HolySite(
    'Карпински манастир',
    'Карпино',
    HolySiteKind.monastery,
    42.1742,
    21.9933,
  ),
  HolySite(
    'Шишевски манастир',
    'Шишево',
    HolySiteKind.monastery,
    41.9520,
    21.3039,
  ),
  HolySite(
    'Кичевски манастир',
    'Кичево',
    HolySiteKind.monastery,
    41.5005,
    21.0074,
  ),
  HolySite(
    'Полошки манастир',
    'Кавадарци',
    HolySiteKind.monastery,
    41.3434,
    21.9635,
  ),
  HolySite(
    'Варошки манастир',
    'Прилеп',
    HolySiteKind.monastery,
    41.3603,
    21.5344,
  ),
  HolySite(
    'Псачки манастир',
    'Псача',
    HolySiteKind.monastery,
    42.1553,
    22.2122,
  ),
  HolySite(
    'Зрзенски манастир',
    'Зрзе',
    HolySiteKind.monastery,
    41.5214,
    21.3417,
  ),
  HolySite(
    'Рајчички манастир',
    'Дебар',
    HolySiteKind.monastery,
    41.5147,
    20.5489,
  ),
  HolySite(
    'Водочки манастир',
    'Водоча',
    HolySiteKind.monastery,
    41.4506,
    22.5900,
  ),
  HolySite(
    'Манастир „Св. Јован Претеча“',
    'Слепче',
    HolySiteKind.monastery,
    41.2261,
    21.1517,
  ),
  HolySite(
    'Поречки манастир',
    'Горни Манастирец',
    HolySiteKind.monastery,
    41.6261,
    21.1942,
  ),
  HolySite(
    'Сливнички манастир',
    'Сливница',
    HolySiteKind.monastery,
    40.9781,
    21.1003,
  ),
  HolySite(
    'Калишки манастир',
    'Калишта',
    HolySiteKind.monastery,
    41.1442,
    20.6500,
  ),
  HolySite(
    'Буковски манастир',
    'Буково',
    HolySiteKind.monastery,
    40.9850,
    21.3294,
  ),
  HolySite(
    'Конечки манастир',
    'Конче',
    HolySiteKind.monastery,
    41.4964,
    22.3783,
  ),
  HolySite(
    'Велгошки манастир „Св. Петка“',
    'Велгошти',
    HolySiteKind.monastery,
    41.1292,
    20.8397,
  ),
  HolySite(
    'Кучевишки манастир',
    'Кучевиште',
    HolySiteKind.monastery,
    42.1319,
    21.4144,
  ),
  HolySite(
    'Манастир „Св. Архангел Михаил“',
    'Берово',
    HolySiteKind.monastery,
    41.7008,
    22.8589,
  ),
  HolySite(
    'Ветерски манастир',
    'Ветерско',
    HolySiteKind.monastery,
    41.8283,
    21.6892,
  ),
  HolySite(
    'Манастир „Св. Никита“',
    'Бањане',
    HolySiteKind.monastery,
    42.1075,
    21.3797,
  ),
  // Churches.
  HolySite(
    'Црква „Св. Софија“',
    'Охрид',
    HolySiteKind.church,
    41.1119,
    20.7939,
  ),
  HolySite(
    'Црква „Св. Јован Канео“',
    'Охрид',
    HolySiteKind.church,
    41.1111,
    20.7887,
  ),
  HolySite(
    'Црква „Св. Климент и Пантелејмон“ (Плаошник)',
    'Охрид',
    HolySiteKind.church,
    41.1122,
    20.7908,
  ),
  HolySite(
    'Црква „Пресвета Богородица Перивлепта“',
    'Охрид',
    HolySiteKind.church,
    41.1142,
    20.7953,
  ),
  HolySite(
    'Соборен храм „Св. Климент Охридски“',
    'Скопје',
    HolySiteKind.church,
    41.9986,
    21.4264,
  ),
  HolySite('Црква „Св. Спас“', 'Скопје', HolySiteKind.church, 42.0008, 21.4358),
  HolySite(
    'Црква „Св. Ѓорѓи“',
    'Старо Нагоричане',
    HolySiteKind.church,
    42.1983,
    21.8286,
  ),
  HolySite(
    'Црква „Св. Ѓорѓи“',
    'Курбиново',
    HolySiteKind.church,
    40.9858,
    21.0850,
  ),
  HolySite(
    'Црква „Св. Никола“',
    'Љуботен',
    HolySiteKind.church,
    42.0972,
    21.4667,
  ),
  HolySite(
    'Црква „Св. Богородица Заумска“',
    'Трпејца',
    HolySiteKind.church,
    40.9489,
    20.7744,
  ),
  HolySite(
    'Црква „Св. Димитриј“',
    'Битола',
    HolySiteKind.church,
    41.0297,
    21.3339,
  ),
  HolySite(
    'Црква „Св. Благовештение“',
    'Прилеп',
    HolySiteKind.church,
    41.3432,
    21.5580,
  ),
  HolySite(
    'Црква „Св. Пантелејмон“',
    'Велес',
    HolySiteKind.church,
    41.7064,
    21.7814,
  ),
  HolySite(
    'Црква „Св. Архангел Михаил“ (Фитијата)',
    'Штип',
    HolySiteKind.church,
    41.7389,
    22.1881,
  ),
  HolySite(
    'Црква „Св. Троица“',
    'Куманово',
    HolySiteKind.church,
    42.1342,
    21.7208,
  ),
];
