import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/data/prayers_data.dart';
import 'package:pravoslaven/services/read_aloud_text.dart';

/// Whether the prayers are the public source's placeholders, which have no
/// Lord's Prayer to check the splitting against.
final bool _placeholderPrayers =
    !PrayersData.prayersList.any(
      (p) => p.id == 'lord_prayer' && p.macedonianText.contains('Оче наш'),
    );

void main() {
  group('normalizeForSpeech', () {
    test('takes out the Creed\'s article numbers', () {
      expect(
        normalizeForSpeech(
          '1. Верувам во Едниот Бог Отец;\n\n2. И во Едниот Господ Исус Христос;',
        ),
        'Верувам во Едниот Бог Отец;\n\nИ во Едниот Господ Исус Христос;',
      );
    });

    test('takes out references, dates and sources in brackets', () {
      expect(
        normalizeForSpeech(
          'Тој напиша посланија (Рим. 16, 7) и се упокои (330-379) во мир. '
          '(Пролог)',
        ),
        'Тој напиша посланија и се упокои во мир.',
      );
      expect(
        normalizeForSpeech('Како што вели Писмото (Матеј 19:21), продај сѐ.'),
        'Како што вели Писмото, продај сѐ.',
      );
    });

    test('keeps the words of a bracketed aside, without the brackets', () {
      expect(
        normalizeForSpeech('И рече (Бог): нека биде светлина.'),
        'И рече Бог: нека биде светлина.',
      );
    });

    test('takes out square-bracket notes, footnote marks and crosses', () {
      expect(
        normalizeForSpeech('Со трпение [трпење] издржа* до крај † Амин.'),
        'Со трпение издржа до крај Амин.',
      );
    });

    test('takes out tags and soft hyphens', () {
      expect(normalizeForSpeech('Прво<br>второ'), 'Прво второ');
      expect(normalizeForSpeech('бла­госло­вен'), 'благословен');
    });

    test('writes out Св. as Свети, Света or Свето by the word after it', () {
      expect(normalizeForSpeech('Св. Никола'), 'Свети Никола');
      expect(normalizeForSpeech('Св. Илија'), 'Свети Илија');
      expect(normalizeForSpeech('Св. Сава'), 'Свети Сава');
      expect(normalizeForSpeech('Св. Петка'), 'Света Петка');
      expect(normalizeForSpeech('Св. Анастасија'), 'Света Анастасија');
      expect(normalizeForSpeech('Св. Гора'), 'Света Гора');
      expect(normalizeForSpeech('Св. Писмо'), 'Свето Писмо');
      expect(normalizeForSpeech('Св. Евангелие'), 'Свето Евангелие');
      expect(
        normalizeForSpeech('на св. апостол Павле'),
        'на свети апостол Павле',
      );
      expect(normalizeForSpeech('Св.Климент'), 'Свети Климент');
    });

    test('writes out the other abbreviations', () {
      expect(normalizeForSpeech('Пресв. Богородица'), 'Пресвета Богородица');
      expect(normalizeForSpeech('Свв. апостоли'), 'Свети апостоли');
      expect(
        normalizeForSpeech('цариник (т.е. закупец)'),
        'цариник тоа е закупец',
      );
      expect(normalizeForSpeech('т. е. на небесата'), 'тоа е на небесата');
      expect(
        normalizeForSpeech('т.н. Јованова Гора'),
        'таканаречениот Јованова Гора',
      );
      expect(
        normalizeForSpeech('болни итн. Пострада'),
        'болни и така натаму. Пострада',
      );
      expect(normalizeForSpeech('Сава и др. По'), 'Сава и други. По');
      expect(normalizeForSpeech('во 1884 г. почнал'), 'во 1884 година почнал');
      expect(
        normalizeForSpeech('во 1891 г. Наскоро'),
        'во 1891 година. Наскоро',
      );
      expect(normalizeForSpeech('о. Игнатиј побара'), 'отец Игнатиј побара');
      expect(
        normalizeForSpeech('Патријархот г. Вартоломеј'),
        'Патријархот господин Вартоломеј',
      );
      expect(normalizeForSpeech('Матеј, 9 гл.'), 'Матеј, 9 глава');
    });

    test('reads Roman centuries as ordinals', () {
      expect(normalizeForSpeech('во IV век'), 'во четвртиот век');
      expect(normalizeForSpeech('од XVIII век'), 'од осумнаесеттиот век');
      expect(normalizeForSpeech('во XI в.'), 'во единаесеттиот век.');
    });

    test('joins lines and collapses spaces, keeping paragraphs', () {
      expect(
        normalizeForSpeech('Оче наш,\n  Кој си на небесата,\n\n\nАмин .'),
        'Оче наш, Кој си на небесата,\n\nАмин.',
      );
    });

    test('drops paragraphs with nothing to say', () {
      expect(normalizeForSpeech('* * *\n\nАмин.'), 'Амин.');
      expect(normalizeForSpeech('   '), '');
    });
  });

  group('splitForSpeech', () {
    test('cuts a text into its sentences, paragraph by paragraph', () {
      expect(
        splitForSpeech(
          'Прва реченица. Втора реченица! Трета?\n\nНов дел… „Цитат“ останува.',
        ),
        [
          'Прва реченица.',
          'Втора реченица!',
          'Трета?',
          'Нов дел…',
          '„Цитат“ останува.',
        ],
      );
    });

    test('does not cut at the abbreviations it writes out', () {
      expect(
        splitForSpeech('Тогаш Св. Никола рече. Пресв. Богородица помогна.'),
        ['Тогаш Свети Никола рече.', 'Пресвета Богородица помогна.'],
      );
    });

    test('cuts a long sentence at its commas, never past the limit', () {
      final sentence = List.generate(30, (i) => 'збор$i збор$i').join(', ');
      final parts = splitForSpeech('$sentence.', maxLength: 80);
      expect(parts.length, greaterThan(1));
      for (final part in parts) {
        expect(part.length, lessThanOrEqualTo(80), reason: part);
      }
      expect(parts.join(' '), '$sentence.');
    });

    test('leaves a long sentence with no comma whole', () {
      final sentence = List.filled(60, 'збор').join(' ');
      expect(splitForSpeech(sentence, maxLength: 80), [sentence]);
    });

    // The public source carries a handful of placeholder prayers instead of
    // the real texts (docs/OPEN_SOURCE.md), so this one only runs here.
    test(
      'reads the Lord\'s Prayer a sentence at a time',
      skip: _placeholderPrayers,
      () {
        final prayer = PrayersData.prayersList.firstWhere(
          (p) => p.id == 'lord_prayer',
        );
        expect(splitForSpeech(prayer.macedonianText), [
          'Оче наш, Кој си на небесата, да се свети името Твое, да дојде '
              'царството Твое, да биде волјата Твоја, како на небото, така и на '
              'земјата; лебот наш насушен дај ни го денес; и прости ни ги '
              'долговите наши, како што им ги проштеваме и ние на нашите '
              'должници; и не нѐ воведувај во искушение, но избави нѐ од '
              'лукавиот.',
          'Зашто Твое е царството, и силата, и славата, во вековите.',
          'Амин.',
        ]);
      },
    );

    test('every prayer gives utterances within the limit', () {
      for (final prayer in PrayersData.prayersList) {
        final parts = splitForSpeech(prayer.macedonianText);
        expect(parts, isNotEmpty, reason: prayer.id);
        for (final part in parts) {
          expect(part.trim(), part, reason: prayer.id);
          expect(part, isNot(contains('\n')), reason: prayer.id);
          expect(RegExp(r'^\d+\.').hasMatch(part), isFalse, reason: part);
        }
      }
    });

    test('nothing to say gives nothing', () {
      expect(splitForSpeech(''), isEmpty);
      expect(splitForSpeech('(Пролог)'), isEmpty);
    });
  });

  test('spokenHeading ends with a full stop', () {
    expect(spokenHeading('Битие, глава 1'), 'Битие, глава 1.');
    expect(
      spokenHeading('Оче наш (Молитва Господова)'),
      'Оче наш Молитва Господова.',
    );
    expect(spokenHeading('Што е ова?'), 'Што е ова?');
    expect(spokenHeading(''), '');
  });
}
