import 'package:flutter/material.dart';

import '../../models/saint.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';
import '../../theme/rubric.dart';
import '../../theme/saint_tile.dart';
import '../../viewmodels/pravoslaven_viewmodel.dart';
import '../../theme/skeleton.dart';
import 'hymns.dart';
import 'info_cards.dart';
import 'row_card.dart';

/// "1 светител", "3 светители".
String saintCountLabel(int count) =>
    '$count ${count == 1 ? 'светител' : 'светители'}';

/// What the saint's record holds, said under the name: "Житие и тропар",
/// "Житие", "Тропар", or "Без житие" for a commemoration the MPC prints no
/// житие for: it is listed because the calendar lists it, and the row says so
/// instead of promising a page.
String? saintHoldsLabel(Saint? saint) {
  if (saint == null) return null;
  final hasLife = saint.hasLife || saint.page != null;
  final hasTroparion =
      (saint.troparion?.trim().isNotEmpty ?? false) ||
      (saint.page?.troparion.trim().isNotEmpty ?? false);
  if (hasLife && hasTroparion) return 'Житие и тропар';
  if (hasLife) return 'Житие';
  if (hasTroparion) return 'Тропар';
  return null;
}

/// The "ПРАЗНУВАЊА" part of the day page: the label with the count on the
/// right, and each commemoration as a card of its own, opening its life.
///
/// The day is computed on the device, so a failed load is an error to
/// report, not a reason to fall back to an "offline preview".
class SaintsOfTheDaySection extends StatelessWidget {
  const SaintsOfTheDaySection({
    super.key,
    required this.orthocalState,
    required this.viewModel,
    required this.onSaintTap,
  });

  final OrthocalUiState orthocalState;
  final PravoslavenViewModel viewModel;

  /// Called with the id of the saint the tapped commemoration is.
  final void Function(String saintId)? onSaintTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final saints =
        orthocalState.kind == OrthocalUiStateKind.success
            ? viewModel.commemorations
            : const <Commemoration>[];
    final Widget body = switch (orthocalState.kind) {
      OrthocalUiStateKind.loading => const SkeletonList(
        semanticLabel: 'Се вчитуваат светителите…',
        count: 3,
      ),
      OrthocalUiStateKind.error => InfoCard(
        icon: Icons.error_outline,
        text: 'Грешка при вчитување на светителите.',
        color: Theme.of(context).colorScheme.error,
      ),
      OrthocalUiStateKind.success =>
        saints.isEmpty
            ? const InfoCard(
              icon: AppIcons.saint,
              text: 'Нема пронајдено светители за денес.',
            )
            : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, saint) in saints.indexed) ...[
                  if (i > 0) const SizedBox(height: AppSpace.s),
                  _SaintCard(
                    saint: saint,
                    rubric: i == 0 && saint.ofTheDay,
                    holds:
                        saint.isFeast
                            ? _feastHolds(saint)
                            : saintHoldsLabel(viewModel.saintById(saint.id)),
                    onTap:
                        (saint.isFeast
                                ? _hymnsOf(saint) == null
                                : onSaintTap == null)
                            ? null
                            : () => _open(context, saint),
                  ),
                ],
              ],
            ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Wraps, so that at large text the count moves under the label.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            const SectionLabel('ПРАЗНУВАЊА'),
            if (saints.any((s) => !s.isFeast))
              Text(
                saintCountLabel(saints.where((s) => !s.isFeast).length),
                style: uiTextStyle(AppType.small, color: c.muted),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.m),
        body,
      ],
    );
  }
}

extension on SaintsOfTheDaySection {
  DayHymns? _hymnsOf(Commemoration feast) =>
      viewModel.hymns.where((h) => h.name == feast.name).firstOrNull;

  String? _feastHolds(Commemoration feast) {
    final hymns = _hymnsOf(feast);
    if (hymns == null) return null;
    return hymns.kontakion == null ? 'Тропар' : 'Тропар и кондак';
  }

  /// A saint opens its page; a feast, with no page of its own, the page of
  /// its troparion and kontakion.
  void _open(BuildContext context, Commemoration entry) {
    final hymns = entry.isFeast ? _hymnsOf(entry) : null;
    if (!entry.isFeast) return onSaintTap?.call(entry.id);
    if (hymns == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (context) => HymnPage(entry: hymns)),
    );
  }
}

class _SaintCard extends StatelessWidget {
  const _SaintCard({
    required this.saint,
    required this.rubric,
    required this.holds,
    required this.onTap,
  });

  final Commemoration saint;

  /// Whether to set "ПРАЗНИК НА ДЕНОТ" over the name.
  final bool rubric;
  final String? holds;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RowCard(
      onTap: onTap,
      leading: SaintTile(name: saint.name),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rubric) ...[
            const Rubric('Празник на денот'),
            const SizedBox(height: 4),
          ],
          Text(
            saint.name,
            style: uiTextStyle(
              AppType.body,
              weight: 600,
              color: c.ink,
              height: 1.3,
            ),
          ),
          if (holds != null) ...[
            const SizedBox(height: 2),
            Text(holds!, style: uiTextStyle(AppType.small, color: c.muted)),
          ],
        ],
      ),
    );
  }
}
