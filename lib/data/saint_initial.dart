/// The letter that stands for a commemoration in its frame.
///
/// Not simply the first letter of the name: nearly every one opens with an
/// honorific, so "Свети Климент", "Свети Наум" and "Светите Седмочисленици"
/// would all be drawn as С. The rank and honorific are skipped and the letter
/// is taken from the first word that actually names anyone.
library;

/// Ranks, honorifics and grammar, which never stand for a saint. What is left
/// after these is the name.
const Set<String> kNameHonorifics = {
  'свети',
  'светиот',
  'светите',
  'света',
  'светата',
  'св',
  'свв',
  'свет',
  'преподобен',
  'преподобна',
  'преподобни',
  'преподобниот',
  'преподобната',
  'преподобните',
  'преподобномаченик',
  'преподобномаченици',
  'преподобномаченичка',
  'маченик',
  'маченичка',
  'маченици',
  'маченица',
  'мачениците',
  'великомаченик',
  'великомаченичка',
  'великомаченици',
  'свештеномаченик',
  'свештеномаченици',
  'новомаченик',
  'новомаченици',
  'првомаченик',
  'страстотрпец',
  'страстотрпци',
  'праведен',
  'праведна',
  'праведни',
  'блажен',
  'блажена',
  'блажени',
  'блажениот',
  'блажената',
  'архиепископ',
  'епископ',
  'митрополит',
  'патријарх',
  'игумен',
  'игуменија',
  'архимандрит',
  'свештеник',
  'презвитер',
  'ѓакон',
  'архиѓакон',
  'монах',
  'монахиња',
  'пустиник',
  'подвижник',
  'исповедник',
  'чудотворец',
  'апостол',
  'апостоли',
  'пророк',
  'пророчица',
  'јуродив',
  'девица',
  'цар',
  'царица',
  'кнез',
  'кнегиња',
  'и',
  'на',
  'во',
  'од',
  'со',
  'заради',
  'нив',
  'него',
  'неа',
  'нејзините',
  'неговите',
  'оние',
  'другарите',
  'сопатници',
  'сопатнички',
};

class SaintInitial {
  const SaintInitial._();

  /// The initial for [name], uppercased. Empty when there is no letter in it.
  static String of(String name) {
    final words =
        name
            .toLowerCase()
            .split(RegExp(r'[^а-шѓјљњќџѕa-z]+'))
            .where((word) => word.isNotEmpty)
            .toList();
    for (final word in words) {
      if (kNameHonorifics.contains(word)) continue;
      return word[0].toUpperCase();
    }
    // Everything was an honorific, so fall back to the first word there is.
    return words.isEmpty ? '' : words.first[0].toUpperCase();
  }
}
