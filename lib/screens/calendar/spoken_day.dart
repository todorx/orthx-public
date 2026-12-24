import '../../models/calendar.dart';
import '../../services/read_aloud_text.dart';
import '../../viewmodels/pravoslaven_viewmodel.dart' show DayHymns;
import 'day_text.dart';
import 'hymns.dart' show spokenHymns;

/// One reading of the day, as it is said: what it is for, and its place in
/// the Bible as the lectionary writes it.
typedef SpokenReading = ({String label, String? display});

/// The Денес tab read aloud, one utterance to a step: the date and the date
/// by the old style; the day's headings, the tone and the week; the fast; the
/// readings, each with its place spoken out; and the troparia of the day.
/// Whatever the day does not have is left out.
List<String> spokenDay({
  required DateTime date,
  required DateTime today,
  required String oldStyleDate,
  required List<String> headings,
  required List<String> chips,
  required FastType fastType,
  required String fastName,
  required List<SpokenReading> readings,
  String? noReadingsText,
  required List<DayHymns> hymns,
}) {
  final out = <String>[];

  final weekday = weekdayNameOf(date);
  final year = date.year == today.year ? '' : ' ${date.year}';
  out.add(
    '${weekday[0].toUpperCase()}${weekday.substring(1)}, '
    '${dayAndMonth(date)}$year.',
  );
  if (oldStyleDate.trim().isNotEmpty) out.add('${oldStyleDate.trim()}.');

  for (final heading in headings) {
    final text = spokenHeading(heading);
    if (text.isNotEmpty) out.add(text);
  }
  final tone = chips.map((c) => c.trim()).where((c) => c.isNotEmpty);
  if (tone.isNotEmpty) out.add('${tone.join('. ')}.');

  out.add('${fastType.displayName}.');
  if (fastName.trim().isNotEmpty) out.add(spokenHeading(fastName));
  out.add(fastType.description);

  if (noReadingsText != null) out.add(noReadingsText);
  for (final reading in readings) {
    final label = reading.label.replaceAll(' · ', ', ');
    final place = spokenReference(reading.display);
    if (place.isEmpty) {
      out.add('$label.');
      continue;
    }
    // A Gospel's book is named "Евангелие по Лука", so "Евангелие: Евангелие
    // по Лука" would say it twice: the label's first word goes, and what
    // follows it (the feast the reading is for) leads instead.
    final head = label.split(', ').first;
    if (place.startsWith(head)) {
      final rest = label.substring(head.length).replaceFirst(', ', '');
      out.add(rest.isEmpty ? '$place.' : '$rest: $place.');
    } else {
      out.add('$label: $place.');
    }
  }

  if (hymns.isNotEmpty) out.add('Тропари на денот.');
  for (final entry in hymns) {
    out.addAll(spokenHymns(entry));
  }
  return out;
}
