import 'package:flutter/material.dart';

import '../../data/saint_icons.dart';
import '../../models/saint.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';
import '../../theme/drop_cap.dart';
import '../../theme/mounted_icon.dart';
import '../../theme/rubric.dart';
import '../../viewmodels/pravoslaven_viewmodel.dart';

/// Opens the page of the saint with [saintId], the id the day's commemoration
/// carries, in a bottom sheet. A saint without a life gets no life, never
/// another saint's.
void showSaintDialog(
  BuildContext context, {
  required PravoslavenViewModel viewModel,
  required String saintId,
}) {
  final saint = viewModel.saintById(saintId);
  if (saint == null) return;
  showAppSheet<void>(
    context: context,
    builder:
        (sheetContext) => SaintDetails(
          saint: saint,
          onClose: () => Navigator.of(sheetContext).pop(),
        ),
  );
}

/// The content of a saint's page, in the sheet over the day and on the
/// saints screen alike: the name, the feast, the troparion and kontakion in
/// a tint card each, the life as flowing text, and, where the saint has a
/// hand-written page, its title and its lesson. A short blessing stands in
/// where nothing else is held. The credit the MPC's licence asks for ends
/// it. The sheet or page around it scrolls; [onClose] adds a close button.
class SaintDetails extends StatelessWidget {
  const SaintDetails({
    super.key,
    required this.saint,
    this.onClose,
    this.iconHeroTag,
    this.showHead = true,
    this.cards = true,
  });

  final Saint saint;

  /// When given, a "Затвори" button ends the content; the sheet passes it.
  final VoidCallback? onClose;

  /// The tag the saint's icon flies by from the list's thumbnail.
  final Object? iconHeroTag;

  /// Whether the icon, the name, the title and the feast open the content;
  /// a [ReadingPage] shows them over its icon instead.
  final bool showHead;

  /// Whether the troparion and kontakion stand in tint cards, as in the
  /// sheet, or on the page itself.
  final bool cards;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reading = SaintReading.of(saint);
    final lesson = saint.lesson?.trim();

    TextStyle prose(double size, {FontStyle? style}) => appTextStyle(
      family: fontSerif,
      size: size,
      height: size >= 17 ? 1.7 : 1.65,
      fontStyle: style,
      color: c.ink,
    );
    // Without the head, the first section opens the content: no gap above.
    var opened = showHead;
    Widget section(
      String label,
      Widget body, {
      bool rubric = false,
      IconData? icon,
    }) {
      final gap = opened ? AppSpace.xxl : 0.0;
      opened = true;
      return Padding(
        padding: EdgeInsets.only(top: gap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            rubric
                ? Rubric(label, icon: icon)
                : IconLabel(
                  icon: icon,
                  color: c.muted,
                  child: SectionLabel(label),
                ),
            const SizedBox(height: AppSpace.m),
            body,
          ],
        ),
      );
    }

    Widget hymn(String label, IconData icon, String text) {
      final words = DropCapText(
        text,
        capColor: c.primaryText,
        style: prose(cards ? 16.5 : 17.5, style: FontStyle.italic),
      );
      return section(
        label,
        rubric: true,
        icon: icon,
        cards
            ? AppCard(
              color: c.primaryTint,
              borderColor: Colors.transparent,
              padding: const EdgeInsets.all(AppSpace.l + 2),
              child: words,
            )
            : words,
      );
    }

    // The first paragraph of the life opens with a cap; the rest follows.
    Widget lifeText(String life) {
      final end = life.indexOf('\n\n');
      if (end < 0) {
        return DropCapText(life, capColor: c.primaryText, style: prose(17.5));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropCapText(
            life.substring(0, end),
            capColor: c.primaryText,
            style: prose(17.5),
          ),
          Text('\n${life.substring(end + 2)}', style: prose(17.5)),
        ],
      );
    }

    final icon = SaintIcons.assetFor(saint.name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHead) ...[
          if (icon != null) ...[
            Center(
              child: MountedIcon(
                asset: icon,
                name: saint.name,
                border: c.surface,
                width: 168,
                height: 220,
                radius: 14,
                borderWidth: 4,
                heroTag: iconHeroTag,
              ),
            ),
            const SizedBox(height: AppSpace.xl),
          ],
          Semantics(
            header: true,
            child: Text(
              saint.name,
              style: headingTextStyle(26, height: 1.25, color: c.ink),
            ),
          ),
          if (saintSubtitle(context, saint) case final below?) ...[
            const SizedBox(height: AppSpace.s),
            below,
          ],
        ],
        if (reading.troparion != null) hymn('ТРОПАР', AppIcons.troparion, reading.troparion!),
        if (reading.kontakion != null) hymn('КОНДАК', AppIcons.kontakion, reading.kontakion!),
        section(
          reading.life == null || isShortLife(reading.life)
              ? 'СПОМЕН'
              : 'ЖИТИЕ',
          reading.life != null
              // A life of a line or two is a note on the commemoration, not
              // a life to read: no drop cap opening a near-empty page.
              ? (isShortLife(reading.life)
                  ? Text(reading.life!.trim(), style: prose(17.5))
                  : lifeText(reading.life!))
              // Nothing is made up for it: the MPC prints no житие for this
              // commemoration, and the page says that.
              : Text(
                'Македонската Православна Црква не објавува житие за овој '
                'спомен во својот календар.',
                style: prose(17.5),
              ),
          icon:
              reading.life == null || isShortLife(reading.life)
                  ? null
                  : AppIcons.life,
        ),
        if (lesson != null && lesson.isNotEmpty)
          section('ДУХОВНА ПОУКА', Text(lesson, style: prose(17.5))),
        // The MPC's lives are used with its permission, and its licence for
        // them asks that it be named.
        if (saint.hasLife && saint.lifeSource == 'mpc') ...[
          const SizedBox(height: AppSpace.xl),
          Text(
            kMpcLifeCredit,
            style: uiTextStyle(AppType.caption, color: c.muted, height: 1.45),
          ),
        ],
        if (onClose != null) ...[
          const SizedBox(height: AppSpace.xxl),
          PillButton(
            label: 'Затвори',
            tone: PillTone.secondary,
            onPressed: onClose,
          ),
        ],
      ],
    );
  }
}

/// What stands under a saint's name: the hand-written title, if any, and the
/// feast; null when there is neither.
Widget? saintSubtitle(BuildContext context, Saint saint) {
  final c = context.colors;
  final local = saint.page;
  final feast = local != null ? 'Спомен: ${local.feastDay}' : feastOf(saint);
  final title = saint.title?.trim();
  final lines = <Widget>[
    if (title != null && title.isNotEmpty)
      Text(
        title,
        style: uiTextStyle(AppType.body, color: c.inkSecondary, height: 1.4),
      ),
    if (feast != null)
      Text(
        feast,
        style: uiTextStyle(
          AppType.small,
          weight: 600,
          color: c.primaryText,
          height: 1.4,
        ),
      ),
  ];
  if (lines.isEmpty) return null;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, line) in lines.indexed) ...[
        if (i > 0) const SizedBox(height: AppSpace.s),
        line,
      ],
    ],
  );
}

/// Whether [life] is a line or two, a note on the commemoration rather than
/// a life: under 200 characters in one paragraph.
bool isShortLife(String? life) {
  if (life == null) return false;
  final text = life.trim();
  return text.length < 200 && !text.contains('\n\n');
}
