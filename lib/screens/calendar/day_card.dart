import 'package:flutter/material.dart';

import '../../models/calendar.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';
import '../../theme/cross_watermark.dart';
import '../../theme/mounted_icon.dart';
import '../../theme/typikon_sign.dart';

/// The darker red of the chips and of the text on the white fast button.
const Color _deeperRed = Color(0xFFA80509);

/// The mat of the mounted icon: the card is red in every theme, so the cream
/// is too.
const Color _cream = Color(0xFFFFF8F0);

/// The day's red card: the old-style date, the headline of the day, the tone
/// and the week as chips, and the fast as a white button that opens its
/// details. A faint white cross shows at the top right; where the day's feast
/// or saint has an icon, the icon stands mounted beside the title instead and
/// the cross is left off, so the two do not fight.
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.oldStyleDate,
    required this.headline,
    required this.moreLines,
    required this.chips,
    required this.fastType,
    required this.onFastTap,
    this.iconAsset,
    this.onIconTap,
    this.rank,
  });

  /// "29 октомври по стар стил"; empty when unknown.
  final String oldStyleDate;

  /// The day's first heading, or its first commemoration; null when the day
  /// has neither (yet).
  final String? headline;

  /// The day's further headings, smaller.
  final List<String> moreLines;

  /// "Глас 6", "23. седмица по Педесетница".
  final List<String> chips;
  final FastType fastType;
  final VoidCallback onFastTap;

  /// The bundled icon of the headline's feast or saint, when there is one.
  final String? iconAsset;

  /// Opens the page of that feast or saint, when there is one.
  final VoidCallback? onIconTap;

  /// The rank of the day's service, drawn as its typikon sign before the
  /// title, in white.
  final TypikonRank? rank;

  /// The headline, and the further headings under it.
  Widget _titles(BuildContext context) {
    final title = Semantics(
      header: true,
      child: Text(
        headline!,
        style: headingTextStyle(
          AppType.headline,
          height: 1.25,
          color: Colors.white,
        ),
      ),
    );
    final sign = rank;
    // The sign stands at the head of the title, centred on its first line.
    final scale = MediaQuery.textScalerOf(context);
    final signSize = scale.scale(18).clamp(18.0, 30.0);
    final firstLine = scale.scale(AppType.headline * 1.25);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sign == null)
          title
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: (firstLine - signSize) / 2,
                  right: AppSpace.s + 2,
                ),
                child: TypikonSign(
                  rank: sign,
                  size: signSize,
                  color: Colors.white,
                ),
              ),
              Expanded(child: title),
            ],
          ),
        for (final line in moreLines) ...[
          const SizedBox(height: 6),
          _moreLine(line),
        ],
      ],
    );
  }

  Widget _moreLine(String line) => Text(
    line,
    style: headingTextStyle(
      17,
      weight: 400,
      height: 1.3,
      color: Colors.white.withValues(alpha: 0.92),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chipFill = c.primaryPressed;
    final icon = iconAsset;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.primary,
        borderRadius: BorderRadius.circular(AppRadius.hero),
      ),
      child: Stack(
        children: [
          // The cross gives way to the day's icon when there is one.
          if (icon == null)
            const Positioned(
              right: -40,
              top: -40,
              width: 180,
              height: 180,
              child: CrossWatermark(),
            ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (oldStyleDate.isNotEmpty)
                  Text(
                    oldStyleDate,
                    style: uiTextStyle(
                      AppType.small,
                      weight: 500,
                      color: const Color(0xFFFFE3E0),
                    ),
                  ),
                if (headline != null) ...[
                  const SizedBox(height: 14),
                  if (icon == null)
                    _titles(context)
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _titles(context)),
                        const SizedBox(width: AppSpace.m),
                        MountedIcon(
                          asset: icon,
                          name: headline!,
                          border: _cream,
                          onTap: onIconTap,
                        ),
                      ],
                    ),
                ] else
                  for (final line in moreLines) ...[
                    const SizedBox(height: 6),
                    _moreLine(line),
                  ],
                if (chips.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: AppSpace.s,
                    runSpacing: AppSpace.s,
                    children: [
                      for (final chip in chips) _RedChip(chip, fill: chipFill),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                _FastButton(fastType: fastType, onTap: onFastTap),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RedChip extends StatelessWidget {
  const _RedChip(this.label, {required this.fill});

  final String label;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Text(
        label,
        style: uiTextStyle(AppType.small, weight: 500, color: Colors.white),
      ),
    );
  }
}

/// The white button of the card: how the day is kept, and a way in to the
/// details.
class _FastButton extends StatelessWidget {
  const _FastButton({required this.fastType, required this.onTap});

  final FastType fastType;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = '${fastType.displayName}. ${fastType.description}';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Icon(
                switch (fastType) {
                  FastType.noFast => AppIcons.fastNone,
                  FastType.dairyFast => AppIcons.fastDairy,
                  FastType.fishFast => AppIcons.fastFish,
                  FastType.oilFast => AppIcons.fastOil,
                  FastType.strictFast => AppIcons.fastStrict,
                },
                size: 20,
                color: _deeperRed,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fastType.displayName,
                      style: uiTextStyle(
                        AppType.body,
                        weight: 700,
                        color: _deeperRed,
                      ),
                    ),
                    Text(
                      fastType.description,
                      style: uiTextStyle(
                        AppType.caption,
                        color: _deeperRed,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.s),
              const Icon(Icons.chevron_right, size: 18, color: _deeperRed),
            ],
          ),
        ),
      ),
    );
  }
}
