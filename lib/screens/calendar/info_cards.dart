import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';

/// A quiet line of explanation on the day page: a state ("loading ...") or a
/// fact ("no Apostle and Gospel today"). No card, no fill.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    this.icon,
    required this.text,
    this.loading = false,
    this.color,
  });

  final IconData? icon;
  final String text;
  final bool loading;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (loading)
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 10),
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: c.primaryText,
                ),
              ),
            )
          else if (icon != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 10),
              child: Icon(icon, size: 18, color: color ?? c.muted),
            ),
          Expanded(
            child: Text(
              text,
              style: uiTextStyle(
                AppType.body,
                color: color ?? c.inkSecondary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A failed load: the message, and a secondary button to try again.
class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: uiTextStyle(
            AppType.body,
            color: Theme.of(context).colorScheme.error,
            height: 1.45,
          ),
        ),
        const SizedBox(height: AppSpace.m),
        PillButton(
          label: 'Обиди се повторно',
          tone: PillTone.secondary,
          expand: false,
          onPressed: onRetry,
        ),
      ],
    );
  }
}
