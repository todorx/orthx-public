import 'package:flutter/material.dart';

import '../../data/bible_book_reference.dart';
import '../../models/bible.dart';
import '../../models/orthocal.dart';
import '../../services/screen_protection.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';
import '../../viewmodels/pravoslaven_viewmodel.dart';
import '../bible_screen.dart' show BibleCopyrightNotice;
import '../../theme/skeleton.dart';
import 'info_cards.dart';
import 'row_card.dart';

/// The "ЧИТАЊА" part of the day page: a label, and each reading as a card of
/// its own.
class ReadingsSection extends StatelessWidget {
  const ReadingsSection({
    super.key,
    required this.orthocalState,
    required this.selectedDate,
    required this.showAdditionalReadings,
    required this.viewModel,
    required this.onRetry,
    required this.onNavigateToBible,
  });

  final OrthocalUiState orthocalState;
  final DateTime selectedDate;
  final bool showAdditionalReadings;
  final PravoslavenViewModel viewModel;
  final VoidCallback onRetry;
  final void Function(String display)? onNavigateToBible;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('ЧИТАЊА'),
        const SizedBox(height: AppSpace.m),
        switch (orthocalState.kind) {
          OrthocalUiStateKind.loading => const SkeletonList(
            semanticLabel: 'Се вчитуваат читањата…',
            count: 2,
          ),
          OrthocalUiStateKind.error => ErrorCard(
            message: orthocalState.message ?? '',
            onRetry: onRetry,
          ),
          OrthocalUiStateKind.success => _ReadingsList(
            orthocalState: orthocalState,
            showAdditionalReadings: showAdditionalReadings,
            viewModel: viewModel,
            onNavigateToBible: onNavigateToBible,
          ),
        },
      ],
    );
  }
}

/// The Apostle and the Gospel read at the Liturgy: the day's own, without
/// the ones for a saint. On a Sunday a feast takes over (before or after
/// Nativity, after Theophany) the feast's are all there is, and they carry a
/// description too; hiding every described reading left those Sundays with
/// "Нема пронајдено четенија". So a described reading shows when the day
/// has no plain one of its kind.
///
/// On a great feast ([feastLevel] 7, of the Theotokos, or 8, of the Lord)
/// the feast's own pair comes first: the Epistle and Gospel that share a
/// description, "Transfiguration" or "Entrance". On a weekday feast of the
/// Lord it is read instead of the weekday's pair; otherwise both are shown,
/// the feast's first.
List<OrthocalReading> liturgyReadings(
  List<OrthocalReading> all, {
  int? feastLevel,
  int? weekday,
}) {
  String kind(OrthocalReading r) => r.source?.trim().toLowerCase() ?? '';
  String label(OrthocalReading r) => (r.description ?? '').trim();
  bool plain(OrthocalReading r) => label(r).isEmpty;

  final epistles = all.where((r) => kind(r) == 'epistle').toList();
  final gospels = all.where((r) => kind(r) == 'gospel').toList();

  if ((feastLevel ?? 0) >= 7) {
    final gospelLabels = {for (final g in gospels) label(g)};
    final feastLabel =
        epistles
            .map(label)
            .where((l) => l.isNotEmpty && gospelLabels.contains(l))
            .firstOrNull;
    if (feastLabel != null) {
      final onlyFeast = feastLevel! >= 8 && weekday != 0;
      List<OrthocalReading> ordered(List<OrthocalReading> ofKind) => [
        ...ofKind.where((r) => label(r) == feastLabel),
        if (!onlyFeast) ...ofKind.where(plain),
      ];
      return [...ordered(epistles), ...ordered(gospels)];
    }
  }

  List<OrthocalReading> pick(List<OrthocalReading> ofKind) {
    final own = ofKind.where(plain).toList();
    return own.isNotEmpty ? own : ofKind.take(1).toList();
  }

  return [...pick(epistles), ...pick(gospels)];
}

/// The service a reading belongs to, in Macedonian, for the readings shown
/// on days without an Apostle and Gospel.
String localizeReadingSource(String? source) {
  final value = source?.trim() ?? '';
  final lower = value.toLowerCase();
  // "1st Hour, Prophecy", "6th Hour".
  final hour = RegExp(
    r'^(1st|3rd|6th|9th) hour\s*(?:,\s*(.*))?$',
  ).firstMatch(lower);
  if (hour != null) {
    final name = switch (hour.group(1)) {
      '1st' => 'Прв час',
      '3rd' => 'Трет час',
      '6th' => 'Шести час',
      _ => 'Деветти час',
    };
    final rest = localizeReadingSource(hour.group(2));
    return rest.isEmpty ? name : '$name, $rest';
  }
  return switch (lower) {
    '' => '',
    'gospel' => 'Свето Евангелие',
    'epistle' => 'Послание',
    'prophecy' => 'Пророштво',
    'vespers' => 'Вечерна',
    'matins gospel' => 'Утринско Евангелие',
    'great blessing of waters' => 'Голем водосвет',
    'matins' => 'Утрена',
    'matins epistle' => 'Утринско Послание',
    'vespers gospel' => 'Вечерно Евангелие',
    'sixth hour' => 'Шести час',
    'cross procession' => 'Литија',
    _ when lower.endsWith('matins gospel') =>
      '${_ordinal(lower)}Утринско Евангелие',
    _ when lower.endsWith('passion gospel') =>
      '${_ordinal(lower)}Страсно Евангелие',
    _ => value,
  };
}

/// Shown where a day has no Apostle and Gospel. Not "no Liturgy": the
/// Presanctified Liturgy of a Lenten Wednesday or Friday has none either.
const String noApostleAndGospelText =
    'На овој ден не се читаат Апостол и Евангелие.';

/// The readings the day's list shows: the Liturgy's Apostle and Gospel, or
/// all of them when [showAdditional] is set. A Lenten weekday has no Apostle
/// or Gospel ([noLiturgy]); the day's other readings, from the Hours and
/// Vespers, are what there is to read.
({List<OrthocalReading> readings, bool noLiturgy}) shownReadings(
  OrthocalDay? day, {
  required bool showAdditional,
}) {
  final all = day?.readings ?? const <OrthocalReading>[];
  final liturgy = liturgyReadings(
    all,
    feastLevel: day?.feastLevel,
    weekday: day?.weekday,
  );
  final noLiturgy = liturgy.isEmpty;
  return (
    readings: showAdditional || noLiturgy ? all : liturgy,
    noLiturgy: noLiturgy,
  );
}

/// "Апостол", "Евангелие", or what the lectionary says the reading is for;
/// a described Apostle or Gospel keeps its kind in front of the occasion.
String readingLabelOf(OrthocalReading reading) {
  final kind = switch (reading.source?.toLowerCase().trim()) {
    'epistle' => 'Апостол',
    'gospel' => 'Евангелие',
    _ => null,
  };
  final description = reading.description?.trim() ?? '';
  if (description.isNotEmpty) {
    final text = localizeReadingDescription(description);
    return kind == null ? text : '$kind · $text';
  }
  if (kind != null) return kind;
  final source = localizeReadingSource(reading.source);
  return source.isEmpty ? 'Читање' : source;
}

class _ReadingsList extends StatelessWidget {
  const _ReadingsList({
    required this.orthocalState,
    required this.showAdditionalReadings,
    required this.viewModel,
    required this.onNavigateToBible,
  });

  final OrthocalUiState orthocalState;
  final bool showAdditionalReadings;
  final PravoslavenViewModel viewModel;
  final void Function(String display)? onNavigateToBible;

  static String labelOf(OrthocalReading reading) => readingLabelOf(reading);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = shownReadings(
      orthocalState.day,
      showAdditional: showAdditionalReadings,
    );
    final readings = shown.readings;
    final noLiturgyReadings = shown.noLiturgy;

    if (readings.isEmpty) {
      return const InfoCard(
        icon: AppIcons.bible,
        text: noApostleAndGospelText,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (noLiturgyReadings) ...[
          const InfoCard(
            icon: AppIcons.bible,
            text: noApostleAndGospelText,
          ),
          const SizedBox(height: AppSpace.s),
        ],
        for (var i = 0; i < readings.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.s),
          Builder(
            builder: (context) {
              final reading = readings[i];
              final localizedDisplay = viewModel.localizeReference(
                reading.display,
              );
              final reference =
                  localizedDisplay.isEmpty
                      ? (reading.display ?? '')
                      : localizedDisplay;
              final label = labelOf(reading);
              return RowCard(
                onTap: () {
                  final display = reading.display;
                  if (display != null &&
                      onNavigateToBible != null &&
                      !BibleBookReference.isComposite(display)) {
                    onNavigateToBible!(
                      localizedDisplay.isEmpty ? display : localizedDisplay,
                    );
                  } else {
                    showReadingDialog(context, reading);
                  }
                },
                onLongPress: () => showReadingDialog(context, reading),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: uiTextStyle(
                        AppType.caption,
                        weight: 600,
                        color: c.primaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reference,
                      style: headingTextStyle(18, height: 1.25, color: c.ink),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  /// The reading's text in a bottom sheet. Opening it asks for capture
  /// protection, as the Bible tab does; closing it gives it back.
  void showReadingDialog(BuildContext context, OrthocalReading reading) {
    final localizedSource = switch (reading.source?.toLowerCase().trim()) {
      'gospel' => 'Евангелие',
      'epistle' => 'Послание',
      _ => localizeReadingSource(reading.source),
    };
    final localizedDisplay = viewModel.localizeReference(reading.display);
    showAppSheet<void>(
      context: context,
      builder:
          (context) => _ReadingSheet(
            source: localizedSource,
            display: localizedDisplay,
            reading: reading,
            viewModel: viewModel,
            onNavigateToBible: onNavigateToBible,
          ),
    );
  }
}

class _ReadingSheet extends StatefulWidget {
  const _ReadingSheet({
    required this.source,
    required this.display,
    required this.reading,
    required this.viewModel,
    required this.onNavigateToBible,
  });

  final String source;
  final String display;
  final OrthocalReading reading;
  final PravoslavenViewModel viewModel;
  final void Function(String display)? onNavigateToBible;

  @override
  State<_ReadingSheet> createState() => _ReadingSheetState();
}

class _ReadingSheetState extends State<_ReadingSheet> {
  List<Verse>? _macedonianVerses;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    ScreenProtection.acquire();
    _load();
  }

  @override
  void dispose() {
    ScreenProtection.release();
    super.dispose();
  }

  Future<void> _load() async {
    final display = widget.reading.display;
    if (display != null) {
      setState(() => _isLoading = true);
      final verses = await widget.viewModel.getMacedonianVersesForReference(
        display,
      );
      if (!mounted) return;
      setState(() {
        _macedonianVerses = verses;
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final display = widget.reading.display;
    final canOpenInBible =
        display != null &&
        widget.onNavigateToBible != null &&
        !BibleBookReference.isComposite(display);
    // The text scrolls inside the sheet so that the notice and the buttons
    // under it stay in view.
    final textHeight = MediaQuery.sizeOf(context).height * 0.5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.source,
          style: uiTextStyle(
            AppType.caption,
            weight: 600,
            color: c.primaryText,
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            widget.display,
            style: headingTextStyle(
              AppType.headline,
              height: 1.25,
              color: c.ink,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.m),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: textHeight),
          child:
              _isLoading
                  ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: c.primaryText,
                      ),
                    ),
                  )
                  : SingleChildScrollView(child: _buildContent(c)),
        ),
        if (_macedonianVerses?.isNotEmpty ?? false) ...[
          const SizedBox(height: AppSpace.s),
          const BibleCopyrightNotice(),
        ],
        const SizedBox(height: AppSpace.l),
        if (canOpenInBible) ...[
          PillButton(
            label: 'Отвори во Библија',
            icon: AppIcons.bible,
            onPressed: () {
              Navigator.of(context).pop();
              widget.onNavigateToBible?.call(
                widget.display.isEmpty ? display : widget.display,
              );
            },
          ),
          const SizedBox(height: AppSpace.s),
        ],
        PillButton(
          label: 'Затвори',
          tone: canOpenInBible ? PillTone.secondary : PillTone.primary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildContent(AppColors c) {
    Widget note(String text) => Text(
      text,
      style: uiTextStyle(AppType.body, color: c.inkSecondary, height: 1.55),
    );
    Widget verseRow(String number, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              '$number ',
              style: uiTextStyle(
                AppType.small,
                weight: 700,
                color: c.primaryText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: appTextStyle(
                family: fontBody,
                size: 17,
                height: 1.6,
                color: c.ink,
              ),
            ),
          ),
        ],
      ),
    );

    if (BibleBookReference.isComposite(widget.reading.display)) {
      return note(
        'Ова читање е составено од повеќе места во Писмото; '
        'текстот не е достапен.',
      );
    }
    final mkVerses = _macedonianVerses;
    if (mkVerses != null && mkVerses.isNotEmpty) {
      // A passage that runs into the next chapter numbers its verses with
      // the chapter, or "13:1" would read as a second verse 1.
      final spansChapters = mkVerses.first.chapter != mkVerses.last.chapter;
      return Column(
        children: [
          for (final verse in mkVerses)
            verseRow(
              spansChapters
                  ? '${verse.chapter}:${verse.verse}'
                  : '${verse.verse}',
              verse.text,
            ),
        ],
      );
    }

    final passage = widget.reading.passage ?? const <OrthocalVerse>[];
    if (passage.isNotEmpty) {
      return Column(
        children: [
          for (final verse in passage)
            verseRow('${verse.verse}', verse.content ?? ''),
        ],
      );
    }

    return note('Нема достапен текст за ова читање.');
  }
}

/// "3rd matins gospel" -> "3. ", or nothing when the source has no number.
String _ordinal(String lower) {
  final number = RegExp(r'^(\d+)(?:st|nd|rd|th)\b').firstMatch(lower);
  return number == null ? '' : '${number.group(1)}. ';
}

/// What a reading is for, in Macedonian. The lectionary labels a feast's or a
/// saint's readings in English ("Transfiguration", "St Gregory"); the engine
/// keeps those words to tell the readings apart, so they are translated only
/// here, where they are shown.
String localizeReadingDescription(String? description) {
  final value = description?.trim() ?? '';
  final lower = value.toLowerCase();
  final numbered = RegExp(r'^(\d+)(?:st|nd|rd|th) reading$').firstMatch(lower);
  if (numbered != null) return '${numbered.group(1)}. читање';
  return _readingDescriptions[lower] ?? value;
}

const Map<String, String> _readingDescriptions = {
  'after the washing of the feet': 'По миењето на нозете',
  'at the washing of the feet': 'На миењето на нозете',
  'at the blessing of waters': 'На водосветот',
  'blessing of waters': 'Водосвет',
  'angels': 'Светите ангели',
  'annunciation': 'Благовештение',
  'apostles': 'Светите апостоли',
  'athanasius': 'Свети Атанасиј',
  'boris and gleb': 'Светите Борис и Глеб',
  'bridegroom': 'Утрена на Младоженецот',
  'church': 'Обновување на храмот',
  'circumcision': 'Обрезание Господово',
  'composite': 'Составно читање',
  'cross': 'Чесниот Крст',
  'departed': 'За упокоените',
  'departed, variant': 'За упокоените (друго читање)',
  'dormition': 'Успение на Пресвета Богородица',
  'earthquake': 'Спомен на земјотресот',
  'elevation': 'Воздвижение на Чесниот Крст',
  'entrance': 'Воведение на Пресвета Богородица',
  'epistle': 'Послание',
  'eve of nativity': 'Бадник',
  'eve of theophany': 'Навечерие на Богојавление',
  'fathers': 'Светите отци',
  'forefathers': 'Светите праотци',
  'forerunner': 'Свети Јован Крстител',
  'gospel': 'Евангелие',
  'hierarchs': 'Светите три јерарси',
  'image': 'Неракотворениот образ Христов',
  'martyrs': 'Светите маченици',
  'meeting': 'Сретение Господово',
  'nativity': 'Рождество Христово',
  'new martyrs': 'Светите новомаченици',
  'new year': 'Црковна Нова година',
  'presanctified': 'Претходноосветена литургија',
  'prophecy': 'Пророштво',
  'prophet elijah': 'Свети пророк Илија',
  'protection': 'Покров на Пресвета Богородица',
  'saints': 'Светителите',
  'saturday after elevation': 'Сабота по Воздвижение',
  'saturday after nativity': 'Сабота по Рождество Христово',
  'saturday after theophany': 'Сабота по Богојавление',
  'saturday before elevation': 'Сабота пред Воздвижение',
  'saturday before nativity': 'Сабота пред Рождество Христово',
  'saturday before theophany': 'Сабота пред Богојавление',
  'sunday after elevation': 'Недела по Воздвижение',
  'sunday after nativity': 'Недела по Рождество Христово',
  'sunday after nativity and theotokos':
      'Недела по Рождество Христово и Собор на Пресвета Богородица',
  'sunday after theophany': 'Недела по Богојавление',
  'sunday before elevation': 'Недела пред Воздвижение',
  'sunday before nativity': 'Недела пред Рождество Христово',
  'sunday before theophany': 'Недела пред Богојавление',
  'sergius': 'Преподобен Сергиј',
  'st alexander': 'Свети Александар',
  'st alexis': 'Свети Алексиј',
  'st andrew': 'Свети Андреј',
  'st anna': 'Света Ана',
  'st anthony': 'Свети Антониј',
  'st basil': 'Свети Василиј',
  'st chariton': 'Свети Харитон',
  'st demetrius': 'Свети Димитриј',
  'st euthymius': 'Свети Ефтимиј',
  'st george': 'Свети Георгиј',
  'st gregory': 'Свети Григориј',
  'st herman': 'Свети Герман',
  'st innocent': 'Свети Инокентиј',
  'st jacob': 'Свети Јаков',
  'st james': 'Свети Јаков',
  'st job': 'Свети Јов',
  'st john': 'Свети Јован',
  'st john chrysostom': 'Свети Јован Златоуст',
  'st john kochurov': 'Свети Јован Кочуров',
  'st jude': 'Свети Јуда',
  'st luke': 'Свети Лука',
  'st mark': 'Свети Марко',
  'st mary': 'Преподобна Марија Египетска',
  'st matthew': 'Свети Матеј',
  'st nicholas': 'Свети Николај',
  'st panteleimon': 'Свети Пантелејмон',
  'st philip': 'Свети Филип',
  'st raphael': 'Свети Рафаил',
  'st sabas': 'Свети Сава',
  'st sabbas': 'Свети Сава',
  'st seraphim': 'Свети Серафим',
  'st sergius': 'Свети Сергиј',
  'st simeon': 'Свети Симеон',
  'st stephen': 'Свети Стефан',
  'st theodore': 'Свети Теодор',
  'st theodosius': 'Свети Теодосиј',
  'st tikhon': 'Свети Тихон',
  'st vladimir': 'Свети Владимир',
  'theophany': 'Богојавление',
  'theotokos': 'Пресвета Богородица',
  'transfiguration': 'Преображение Господово',
  'unmercenaries': 'Светите бесребреници',
  'vespers': 'Вечерна',
  'alternate': 'Друго читање',
  'at vespers': 'На вечерна',
  'either saint': 'За светителот',
};
