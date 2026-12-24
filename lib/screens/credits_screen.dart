import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import 'bible_notice.dart';
import 'legal_screen.dart';

/// Where the public source of this version is published, which the GPL
/// requires the app to offer. Empty until the public repository exists; the
/// App Store build must not ship with it empty (see docs/OPEN_SOURCE.md).
const String kPublicSourceUrl = 'https://github.com/todorx/orthx-public';

/// One credit: who or what, the words the licence or the giver asks for, and
/// the links that go with them. [docAsset] adds a link to a longer list in
/// the app.
class _Credit {
  const _Credit(
    this.title,
    this.paragraphs, {
    this.links = const [],
    this.docAsset,
    this.docTitle,
  });

  final String title;
  final List<String> paragraphs;
  final List<(String, String)> links;
  final String? docAsset;
  final String? docTitle;
}

// Kept in step with the "Attribution" section of README.md and with
// docs/ICON_CREDITS.md. The launcher-icon credit gives what CC BY-SA 3.0
// asks for: the author, the licence and a link to each.
const List<_Credit> _credits = [
  _Credit(
    'Македонска Православна Црква – Охридска Архиепископија',
    [
      'Календарот и споменувањата на светителите се објавени со '
          'дозвола од Македонската Православна Црква – Охридска Архиепископија.',
    ],
    links: [('mpc.org.mk', 'http://www.mpc.org.mk/Kalendar')],
  ),
  _Credit(
    'OrthoCal',
    [
      'Дел од податоците за светителите се од OrthoCal. Литургискиот '
          'пресметувач е пренесен од orthocal-python (лиценца MIT).',
    ],
    links: [
      ('orthocal-python', 'https://github.com/brianglass/orthocal-python'),
    ],
  ),
  _Credit('Светото Писмо', [kBibleCopyrightNotice]),
  _Credit(
    'Икони на празници и светители',
    [
      'Иконите се во јавна сопственост, од Wikimedia Commons, најмногу од '
          'Галеријата на икони во Охрид. Изворот, авторот и лиценцата на '
          'секоја се наведени во списокот.',
    ],
    docAsset: kIconCreditsAsset,
    docTitle: 'Список на икони',
  ),
  _Credit(
    'Мапа',
    [
      '© OpenMapTiles, податоци © соработниците на OpenStreetMap '
          '(лиценца ODbL), плочки од OpenFreeMap. Имињата и координатите на '
          'манастирите и црквите се од Wikidata (CC0); границата на државата '
          'е од Natural Earth (јавна сопственост).',
    ],
    links: [
      ('OpenFreeMap', 'https://openfreemap.org'),
      ('OpenMapTiles', 'https://openmaptiles.org'),
      ('OpenStreetMap', 'https://www.openstreetmap.org/copyright'),
    ],
  ),
  _Credit(
    'Читање на глас',
    [
      'Говорниот синтетизатор RHVoice (© Olga Yakovleva и соработниците на '
          'RHVoice, GNU GPL), вграден во апликацијата (на iOS преку RHVoice-spm).',
      'Македонскиот глас „Suze“ © UNICEF, под лиценца Creative Commons '
          'Attribution-NonCommercial-NoDerivatives 4.0. Изработен од Групата '
          'за говор при ФЕИТ, Универзитет „Св. Кирил и Методиј“ – Скопје, во '
          'проектот на УНИЦЕФ во Северна Македонија „Вклучување на децата со '
          'попреченост во предучилишното образование“. Глас: Сузана '
          'Тодоровска. Гласот е вклучен неизменет.',
    ],
    links: [
      ('RHVoice', 'https://github.com/RHVoice/RHVoice'),
      ('Suze', 'https://github.com/RHVoice/suze-mkd'),
      ('CC BY-NC-ND 4.0', 'https://creativecommons.org/licenses/by-nc-nd/4.0/'),
    ],
  ),
  _Credit(
    'Слободен софтвер',
    [
      'Кодот на апликацијата е слободен софтвер под лиценцата GNU General '
          'Public License, верзија 3 или подоцнежна, со дополнителна дозвола '
          'за дистрибуција преку App Store. Текстот на Светото Писмо, '
          'календарот и молитвите не се дел од таа лиценца.',
    ],
    links: [
      ('GNU GPL v3', 'https://www.gnu.org/licenses/gpl-3.0.html'),
      if (kPublicSourceUrl != '') ('Изворен код', kPublicSourceUrl),
    ],
  ),
  _Credit(
    'Фонтови',
    [
      'Manrope — © the Manrope Project Authors, SIL Open Font License 1.1. '
          'Lora — © the Lora Project Authors, SIL Open Font License 1.1. '
          'OpenDyslexic — © Abbie Gonzalez, SIL Open Font License 1.1.',
    ],
    links: [
      ('Manrope', 'https://github.com/googlefonts/manrope'),
      ('Lora', 'https://github.com/cyrealtype/Lora-Cyrillic'),
      ('OpenDyslexic', 'https://opendyslexic.org'),
      ('SIL OFL 1.1', 'https://openfontlicense.org'),
    ],
  ),
];

/// Заслуги: whom the app's content, art, map and type come from.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: Column(
          children: [
            PageTopBar(
              title: 'Заслуги',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  kPageMargin,
                  AppSpace.s,
                  kPageMargin,
                  AppSpace.xxxl,
                ),
                children: [
                  for (final credit in _credits) ...[
                    _CreditCard(credit),
                    const SizedBox(height: AppSpace.m),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreditCard extends StatelessWidget {
  const _CreditCard(this.credit);

  final _Credit credit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final linkStyle = uiTextStyle(
      AppType.body,
      weight: 600,
      color: c.primaryText,
    ).copyWith(
      decoration: TextDecoration.underline,
      decorationColor: c.primaryText,
    );
    Widget link(String label, VoidCallback onTap) => Pressable(
      onTap: onTap,
      child: Semantics(
        link: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.touch),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(label, style: linkStyle),
          ),
        ),
      ),
    );
    return AppCard(
      radius: AppRadius.row,
      padding: const EdgeInsets.all(AppSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              credit.title,
              style: headingTextStyle(AppType.lead, color: c.ink),
            ),
          ),
          for (final p in credit.paragraphs) ...[
            const SizedBox(height: AppSpace.s),
            Text(
              p,
              style: uiTextStyle(AppType.body, height: 1.5, color: c.ink),
            ),
          ],
          for (final (label, url) in credit.links)
            link(label, () => openExternalLink(url)),
          if (credit.docAsset != null)
            link(
              credit.docTitle!,
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder:
                      (_) => LegalDocumentScreen(
                        title: credit.docTitle!,
                        asset: credit.docAsset!,
                      ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
