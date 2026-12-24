import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/prayers_data.dart';
import '../models/prayer.dart';
import '../services/read_aloud.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../theme/drop_cap.dart';
import '../theme/read_aloud_controls.dart';
import '../theme/rubric.dart';
import '../theme/title_hero.dart';
import '../theme/word_fit_text.dart';
import '../viewmodels/pravoslaven_viewmodel.dart';

/// The Молитви tab: filter chips, a suggestion for the hour, and the prayers
/// as separate cards grouped by kind. A tapped prayer opens as a page with a
/// back button, in the tab (so the tab bar stays), its title flying there from
/// the card.
class PrayersScreen extends StatefulWidget {
  const PrayersScreen({
    super.key,
    required this.viewModel,
    this.now,
    this.navigatorKey,
  });

  final PravoslavenViewModel viewModel;

  /// The clock, so that the suggestion for the hour can be tested.
  final DateTime Function()? now;

  /// Exposed to [HomeShell] so the Android back button pops an open prayer
  /// before leaving the tab.
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<PrayersScreen> createState() => _PrayersScreenState();
}

class _PrayersScreenState extends State<PrayersScreen> {
  /// The tab's own hero controller: the app's belongs to the root navigator.
  final HeroController _heroes = HeroController();

  @override
  Widget build(BuildContext context) {
    return HeroControllerScope.none(
      child: Navigator(
        key: widget.navigatorKey,
        observers: [_heroes],
        onGenerateRoute:
            (settings) => MaterialPageRoute<void>(
              settings: settings,
              builder:
                  (context) => _PrayersList(
                    viewModel: widget.viewModel,
                    now: widget.now,
                  ),
            ),
      ),
    );
  }
}

class _PrayersList extends StatefulWidget {
  const _PrayersList({required this.viewModel, this.now});

  final PravoslavenViewModel viewModel;
  final DateTime Function()? now;

  @override
  State<_PrayersList> createState() => _PrayersListState();
}

const String _favorites = 'Омилени';

/// The kinds of prayer in the order the screen shows them.
const List<String> _categories = [
  'Основни молитви',
  'Утрински молитви',
  'Вечерни молитви',
  'Секојдневни молитви',
];

/// What to pray now: the label over the card and the kind of prayer to take
/// it from. 05:00-11:59 is the morning, 18:00-04:59 the evening.
({String label, String spoken, String category}) suggestionFor(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 12) {
    return (
      label: 'ЗА УТРОВО',
      spoken: 'За утрово',
      category: 'Утрински молитви',
    );
  }
  if (h >= 18 || h < 5) {
    return (
      label: 'ЗА ВЕЧЕРВА',
      spoken: 'За вечерва',
      category: 'Вечерни молитви',
    );
  }
  return (
    label: 'ЗА ДЕНЕС',
    spoken: 'За денес',
    category: 'Секојдневни молитви',
  );
}

class _PrayersListState extends State<_PrayersList> {
  /// Opens [prayer] as a page over the list, in the tab.
  void _openPrayer(Prayer prayer) {
    final vm = widget.viewModel;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (context) => ListenableBuilder(
              listenable: vm,
              builder:
                  (context, _) => ColoredBox(
                    color: context.colors.page,
                    child: _PrayerPage(
                      prayer: prayer,
                      isFavorite: vm.favoritePrayerIds.contains(prayer.id),
                      onToggleFavorite:
                          () => vm.toggleFavoritePrayer(prayer.id),
                      onBack: () => Navigator.of(context).maybePop(),
                    ),
                  ),
            ),
      ),
    );
  }

  /// A label over a group of prayers, each prayer a card of its own with
  /// 10 px between them.
  Widget _group(String label, List<Prayer> prayers, Set<String> favorites) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(label.toUpperCase()),
        const SizedBox(height: 10),
        for (var i = 0; i < prayers.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _PrayerCard(
            prayer: prayers[i],
            isFavorite: favorites.contains(prayers[i].id),
            onOpen: () => _openPrayer(prayers[i]),
            onToggleFavorite:
                () => widget.viewModel.toggleFavoritePrayer(prayers[i].id),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final favoriteIds = vm.favoritePrayerIds;

        // The prayers the reader has hearted come first, in a group of their
        // own, and are not listed again under their kind: no filter to switch
        // on, and a prayer is in one place only.
        final favorites = [
          for (final p in PrayersData.prayersList)
            if (favoriteIds.contains(p.id)) p,
        ];
        final rest = [
          for (final p in PrayersData.prayersList)
            if (!favoriteIds.contains(p.id)) p,
        ];

        final suggestion = suggestionFor((widget.now ?? DateTime.now)());
        final suggested =
            PrayersData.prayersList
                .where((p) => p.category == suggestion.category)
                .firstOrNull;

        Widget section(String label, List<Prayer> prayers) => Padding(
          padding: const EdgeInsets.fromLTRB(kPageMargin, 18, kPageMargin, 0),
          child: _group(label, prayers, favoriteIds),
        );

        final top = MediaQuery.paddingOf(context).top;
        return ListView(
          padding: EdgeInsets.only(top: top + AppSpace.m, bottom: AppSpace.xxl),
          children: [
            if (suggested != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kPageMargin,
                  0,
                  kPageMargin,
                  0,
                ),
                child: _SuggestionCard(
                  label: suggestion.label,
                  spoken: suggestion.spoken,
                  prayer: suggested,
                  onTap: () => _openPrayer(suggested),
                ),
              ),
            if (favorites.isNotEmpty) section(_favorites, favorites),
            for (final category in _categories)
              if (rest.any((p) => p.category == category))
                section(
                  category,
                  rest.where((p) => p.category == category).toList(),
                ),
            if (favorites.isEmpty) const _FavoritesHint(),
          ],
        );
      },
    );
  }
}

/// The filled red card: a prayer for the hour, and a white arrow.
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.label,
    required this.spoken,
    required this.prayer,
    required this.onTap,
  });

  final String label;
  final String spoken;
  final Prayer prayer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      color: c.primary,
      borderColor: Colors.transparent,
      radius: AppRadius.bigCard,
      padding: const EdgeInsets.all(20),
      semanticLabel: '$spoken: ${prayer.title}',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: uiTextStyle(
                    AppType.caption,
                    weight: 600,
                    letterSpacing: 1.2,
                    color: const Color(0xFFFFE3E0),
                  ),
                ),
                const SizedBox(height: 6),
                WordFitText(
                  prayer.title,
                  style: headingTextStyle(21, height: 1.25, color: c.onPrimary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.l),
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: ExcludeSemantics(
              child: Icon(Icons.arrow_forward, size: 22, color: c.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// One prayer as its own card: the title and the standfirst open it, the heart
/// beside them is a button of its own.
class _PrayerCard extends StatelessWidget {
  const _PrayerCard({
    required this.prayer,
    required this.isFavorite,
    required this.onOpen,
    required this.onToggleFavorite,
  });

  final Prayer prayer;
  final bool isFavorite;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: '${prayer.title}. ${prayer.description}',
              excludeSemantics: true,
              onTap: onOpen,
              child: Pressable(
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 0, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TitleHero(
                        tag: 'prayer:${prayer.id}',
                        text: prayer.title,
                        style: uiTextStyle(
                          16,
                          weight: 600,
                          height: 1.3,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        prayer.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: uiTextStyle(
                          AppType.small,
                          height: 1.4,
                          color: c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _HeartButton(
            isFavorite: isFavorite,
            label:
                '${isFavorite ? 'Тргни од омилени' : 'Додај во омилени'}: '
                '${prayer.title}',
            onTap: onToggleFavorite,
          ),
        ],
      ),
    );
  }
}

/// A heart that is filled when the prayer is a favourite. 56 square.
class _HeartButton extends StatelessWidget {
  const _HeartButton({
    required this.isFavorite,
    required this.label,
    required this.onTap,
  });

  final bool isFavorite;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        // A light tap under the finger as the heart fills or empties.
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        scale: 0.88,
        child: SizedBox(
          width: 56,
          height: 56,
          child: Icon(
            isFavorite ? Icons.favorite : Icons.favorite_border,
            size: 22,
            color: context.colors.primaryText,
          ),
        ),
      ),
    );
  }
}

/// Said once under the list while no prayer is hearted: what the hearts are
/// for, since there is no "Омилени" filter to find out from.
class _FavoritesHint extends StatelessWidget {
  const _FavoritesHint();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(kPageMargin, 24, kPageMargin, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.favorite_border, size: 18, color: c.muted),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child: Text(
              'Допрете го срцето до молитвата за да ја закачите најгоре.',
              style: uiTextStyle(AppType.small, height: 1.45, color: c.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// What a prayer is read aloud as: its title, then its text a sentence at a
/// time.
List<String> spokenPrayer(Prayer prayer) => [
  spokenHeading(prayer.title),
  ...splitForSpeech(prayer.macedonianText),
];

/// A prayer to read: a back button, the listen button and the favourite
/// heart on top, then the title and the text in the serif, line breaks as the
/// text has them. While it is read aloud, the reading bar floats at the
/// bottom.
class _PrayerPage extends StatefulWidget {
  const _PrayerPage({
    required this.prayer,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onBack,
  });

  final Prayer prayer;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onBack;

  @override
  State<_PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<_PrayerPage> {
  final ValueNotifier<double> _size = ValueNotifier<double>(19);

  /// What this page reads aloud as.
  late final String _readingOwner = 'prayer:${widget.prayer.id}';

  @override
  void dispose() {
    ReadAloud.instance.stopFor(_readingOwner);
    _size.dispose();
    super.dispose();
  }

  void _listen() =>
      ReadAloud.instance.speak(_readingOwner, spokenPrayer(widget.prayer));

  void _showSize() {
    showAppSheet<void>(
      context: context,
      builder:
          (sheetContext) => ValueListenableBuilder<double>(
            valueListenable: _size,
            builder: (context, size, _) {
              final c = context.colors;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Големина на текстот',
                      style: headingTextStyle(AppType.title, color: c.ink),
                    ),
                  ),
                  const SizedBox(height: AppSpace.l),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleIconButton(
                        icon: Icons.remove,
                        label: 'Помали букви',
                        onTap: size > 15 ? () => _size.value = size - 2 : null,
                      ),
                      SizedBox(
                        width: 88,
                        child: Text(
                          '${size.round()}',
                          textAlign: TextAlign.center,
                          style: uiTextStyle(
                            AppType.title,
                            weight: 700,
                            color: c.ink,
                          ),
                        ),
                      ),
                      CircleIconButton(
                        icon: Icons.add,
                        label: 'Поголеми букви',
                        onTap: size < 31 ? () => _size.value = size + 2 : null,
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prayer = widget.prayer;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            kPageMargin - 2,
            MediaQuery.paddingOf(context).top + AppSpace.s,
            AppSpace.s,
            AppSpace.s,
          ),
          child: Row(
            children: [
              CircleIconButton(
                icon: Icons.chevron_left,
                label: 'Назад кон молитвите',
                onTap: widget.onBack,
              ),
              const Spacer(),
              ListenButton(
                owner: _readingOwner,
                label: 'Слушај ја молитвата на глас',
                style: ListenButtonStyle.plain,
                size: 56,
                onListen: _listen,
              ),
              _SizeButton(onTap: _showSize),
              _HeartButton(
                isFavorite: widget.isFavorite,
                label:
                    '${widget.isFavorite ? 'Тргни од омилени' : 'Додај во омилени'}: '
                    '${prayer.title}',
                onTap: widget.onToggleFavorite,
              ),
            ],
          ),
        ),
        Expanded(child: _text(context)),
        ReadAloudBar(owner: _readingOwner),
      ],
    );
  }

  Widget _text(BuildContext context) {
    final c = context.colors;
    final prayer = widget.prayer;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 8, 26, AppSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: TitleHero(
              tag: 'prayer:${prayer.id}',
              text: prayer.title,
              style: headingTextStyle(
                AppType.headline + 4,
                height: 1.22,
                color: c.ink,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s),
          Text(
            prayer.description,
            style: uiTextStyle(AppType.small + 1, height: 1.45, color: c.muted),
          ),
          const SizedBox(height: AppSpace.xxl),
          ValueListenableBuilder<double>(
            valueListenable: _size,
            builder: (context, size, _) {
              final style = appTextStyle(
                family: fontSerif,
                size: size,
                height: 1.7,
                color: c.ink,
              );
              // The closing Амин. is set apart, in the red.
              final (:body, :amen) = splitAmen(prayer.macedonianText);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropCapText(body, style: style, capColor: c.primaryText),
                  if (amen != null)
                    Semantics(
                      label: amen,
                      excludeSemantics: true,
                      child: Text(
                        '\n$amen',
                        style: style.copyWith(color: c.primaryText),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SizeButton extends StatelessWidget {
  const _SizeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Големина на текстот',
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        scale: 0.9,
        child: SizedBox(
          width: 56,
          height: 56,
          child: Center(
            child: Text(
              'Аа',
              style: appTextStyle(
                family: fontSerif,
                size: 18,
                weight: 700,
                color: context.colors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
