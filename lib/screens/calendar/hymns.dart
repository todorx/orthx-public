import 'package:flutter/material.dart';

import '../../data/saint_icons.dart';
import '../../services/read_aloud.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';
import '../../theme/drop_cap.dart';
import '../../theme/read_aloud_controls.dart';
import '../../theme/reading_page.dart';
import '../../theme/readable_width.dart';
import '../../theme/rubric.dart';
import '../../theme/title_hero.dart';
import '../../viewmodels/pravoslaven_viewmodel.dart';
import 'row_card.dart';

/// The day's troparia and kontakia, each a card with the name of the feast or
/// saint it is sung to; a card opens a page with the hymns.
class HymnsSection extends StatelessWidget {
  const HymnsSection({super.key, required this.hymns});

  final List<DayHymns> hymns;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('ТРОПАРИ'),
        const SizedBox(height: AppSpace.m),
        for (final (index, entry) in hymns.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpace.s),
          RowCard(
            onTap:
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder:
                        (context) => HymnPage(
                          entry: entry,
                          heroTag: _titleTag(index, entry),
                        ),
                  ),
                ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TitleHero(
                  tag: _titleTag(index, entry),
                  text: entry.name,
                  style: headingTextStyle(17, height: 1.3, color: c.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.kontakion == null ? 'Тропар' : 'Тропар и кондак',
                  style: uiTextStyle(AppType.small, color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The tag a hymn's title flies by from its row to its page.
String _titleTag(int index, DayHymns entry) => 'hymn:$index:${entry.name}';

/// What a feast's or saint's hymns are read aloud as: the name, then the
/// troparion and the kontakion, each announced.
List<String> spokenHymns(DayHymns entry) => [
  spokenHeading(entry.name),
  'Тропар.',
  ...splitForSpeech(entry.troparion),
  if (entry.kontakion case final kontakion?) ...[
    'Кондак.',
    ...splitForSpeech(kontakion),
  ],
];

/// One feast's or saint's troparion and kontakion on a page of their own,
/// with a listen button beside the back button.
class HymnPage extends StatefulWidget {
  const HymnPage({super.key, required this.entry, this.heroTag});

  final DayHymns entry;

  /// The tag of the row's title, which flies to this page's.
  final Object? heroTag;

  @override
  State<HymnPage> createState() => _HymnPageState();
}

class _HymnPageState extends State<HymnPage> {
  /// What this page reads aloud as.
  late final String _readingOwner = 'hymns:${widget.entry.name}';

  @override
  void dispose() {
    ReadAloud.instance.stopFor(_readingOwner);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final c = context.colors;
    // Each hymn on the page itself, under its red rubric.
    Widget hymn(String label, IconData icon, String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Rubric(label, icon: icon),
        const SizedBox(height: AppSpace.m),
        DropCapText(
          text,
          capColor: c.primaryText,
          style: appTextStyle(
            family: fontBody,
            size: 17.5,
            height: 1.65,
            color: c.ink,
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: c.page,
      body: ReadableWidth(
        child: ReadingPage(
          icon: SaintIcons.assetFor(entry.name),
          title: entry.name,
          titleHeroTag: widget.heroTag,
          onBack: () => Navigator.of(context).pop(),
          backLabel: 'Назад кон календарот',
          trailing: ListenButton(
            owner: _readingOwner,
            label:
                entry.kontakion == null
                    ? 'Слушај го тропарот на глас'
                    : 'Слушај ги тропарот и кондакот на глас',
            onListen:
                () =>
                    ReadAloud.instance.speak(_readingOwner, spokenHymns(entry)),
          ),
          overlay: ReadAloudBar(owner: _readingOwner, bottomSafeArea: true),
          children: [
            hymn('Тропар', AppIcons.troparion, entry.troparion),
            if (entry.kontakion case final kontakion?) ...[
              const SizedBox(height: AppSpace.xxl),
              hymn('Кондак', AppIcons.kontakion, kontakion),
            ],
            const SizedBox(height: AppSpace.xxl),
            Text(
              'Текст: Македонска Православна Црква — Охридска Архиепископија',
              textAlign: TextAlign.center,
              style: uiTextStyle(AppType.caption, color: c.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
