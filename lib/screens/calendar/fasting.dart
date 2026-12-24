import 'package:flutter/material.dart';

import '../../models/calendar.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';

/// Opens the details of the day's fast in a bottom sheet.
Future<void> showFastSheet(
  BuildContext context, {
  required FastType fastType,
  required String fastName,
  bool faithfulRule = true,
}) {
  return showAppSheet<void>(
    context: context,
    builder:
        (_) => FastDetails(
          fastType: fastType,
          fastName: fastName,
          faithfulRule: faithfulRule,
        ),
  );
}

/// What the MPC's table of the fasts adds under it: on a house slava, a name
/// day or a panagija, fish is blessed on a day that would be kept without it.
const String fishOnSlavaNote =
    'Кога има куќна слава, именден или панагија, благословено е да се '
    'употребува и риба.';

/// The content of the fast sheet: how the day is kept, the name of the fast it
/// belongs to, and what is allowed.
class FastDetails extends StatelessWidget {
  const FastDetails({
    super.key,
    required this.fastType,
    required this.fastName,
    this.faithfulRule = true,
  });

  final FastType fastType;
  final String fastName;

  /// Whether the day is kept by the rule for the faithful, which the slava
  /// note belongs to, rather than by the monastic rule of the Typikon.
  final bool faithfulRule;

  /// The note shows on the days kept stricter than fish, on which a slava,
  /// name day or panagija loosens the fast.
  bool get _showsSlavaNote =>
      faithfulRule &&
      (fastType == FastType.strictFast || fastType == FastType.oilFast);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            fastType.displayName,
            style: headingTextStyle(
              AppType.headline,
              height: 1.25,
              color: c.ink,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s),
        Text(
          fastName,
          style: uiTextStyle(
            AppType.body,
            weight: 600,
            color: c.primaryText,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpace.m),
        Text(
          fastType.description,
          style: uiTextStyle(AppType.lead, color: c.inkSecondary, height: 1.55),
        ),
        if (_showsSlavaNote) ...[
          const SizedBox(height: AppSpace.m),
          Text(
            '* $fishOnSlavaNote',
            style: uiTextStyle(
              AppType.body,
              color: c.inkSecondary,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: AppSpace.xxl),
        PillButton(
          label: 'Затвори',
          tone: PillTone.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
