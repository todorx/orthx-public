import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_features.dart';
import '../app_version.dart';
import '../services/app_preferences.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../theme/cross_watermark.dart';
import 'accessibility.dart';
import 'credits_screen.dart';
import 'legal_screen.dart';
import 'notification_settings_flow.dart';

/// The Откриј tab: the way in to the saints and the holy sites, and every
/// setting the side drawer used to hold.
///
/// The behaviour of the settings lives with the shell (it owns the
/// notification schedule, the fasting rule and the theme); this screen shows
/// them and calls back.
class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({
    super.key,
    required this.onOpenSaints,
    required this.onOpenHolySites,
    required this.notificationSettings,
    required this.onToggleNotification,
    required this.onPickNotificationTime,
    required this.monasticFasting,
    required this.onMonasticFasting,
    required this.showAdditionalReadings,
    required this.onShowAdditionalReadings,
  });

  final VoidCallback onOpenSaints;
  final VoidCallback onOpenHolySites;
  final DailyNotificationSettings notificationSettings;
  final ValueChanged<bool> onToggleNotification;
  final VoidCallback onPickNotificationTime;
  final bool monasticFasting;
  final ValueChanged<bool> onMonasticFasting;
  final bool showAdditionalReadings;
  final ValueChanged<bool> onShowAdditionalReadings;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final holySites = _BigCard(
      title: 'Светињи',
      subtitle: 'Мапа на манастири и цркви',
      onTap: onOpenHolySites,
      filled: false,
    );
    final saints = _BigCard(
      title: 'Светители',
      subtitle: 'Житија, со пребарување',
      onTap: onOpenSaints,
      filled: true,
      icon: AppIcons.saint,
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(
        kPageMargin,
        top + AppSpace.l,
        kPageMargin,
        AppSpace.xxl,
      ),
      children: [
        if (kSaintsTabVisible)
          // Side by side only while a card is wide enough for its words: at a
          // large text size they run one above the other.
          _largeText(context)
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  saints,
                  const SizedBox(height: AppSpace.m),
                  holySites,
                ],
              )
              : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: saints),
                    const SizedBox(width: AppSpace.m),
                    Expanded(child: holySites),
                  ],
                ),
              )
        else
          holySites,
        const SizedBox(height: 18),
        const SectionLabel('ПОСТАВУВАЊА'),
        const SizedBox(height: 10),
        NotificationCard(
          settings: notificationSettings,
          onToggle: onToggleNotification,
          onPickTime: onPickNotificationTime,
        ),
        const SizedBox(height: AppSpace.s),
        ListenableBuilder(
          listenable: Listenable.merge([appTextScale, highContrast]),
          builder:
              (context, _) => SettingsCard(
                title: 'Пристапност',
                subtitle: accessibilitySummary(),
                onTap: () => showAccessibilitySheet(context),
              ),
        ),
        const SizedBox(height: AppSpace.s),
        SettingsSwitchCard(
          title: 'Монашки пост',
          subtitle:
              monasticFasting
                  ? 'Пост според Типикот'
                  : 'Пост за мирјани, според календарот на МПЦ',
          value: monasticFasting,
          onChanged: onMonasticFasting,
        ),
        const SizedBox(height: AppSpace.s),
        SettingsSwitchCard(
          title: 'Дополнителни читања',
          subtitle: 'Сите читања за денот',
          value: showAdditionalReadings,
          onChanged: onShowAdditionalReadings,
        ),
        const SizedBox(height: 18),
        const SectionLabel('ЗА АПЛИКАЦИЈАТА'),
        const SizedBox(height: 10),
        const _AboutRows(),
      ],
    );
  }
}

/// Whether the text size is large enough that the two cards at the top cannot
/// share a row, and the church drawing cannot sit behind the text.
bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.15;

/// One of the two large cards at the top, filled red or white, with the
/// title and its note at the foot of the card.
class _BigCard extends StatelessWidget {
  const _BigCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.filled,
    this.icon,
  });

  /// The card's height: room for the church drawing above the title.
  static const double _height = 212;

  /// The card's height less its padding, so the text sits at the foot.
  static const double _innerHeight = _height - 2 * 18;

  /// The church drawing's height in the white card: sized to stay strictly
  /// above the card's title on standard phone widths.
  static const double _churchHeight = 100;

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool filled;

  /// Stands above the title.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    final fg = filled ? Colors.white : c.ink;
    final large = _largeText(context);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // One word, so it shrinks to the card rather than breaking.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            maxLines: 1,
            softWrap: false,
            style: headingTextStyle(AppType.title, color: fg),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: uiTextStyle(
            AppType.small,
            height: 1.4,
            color: filled ? const Color(0xFFFFF1EF) : c.inkSecondary,
          ),
        ),
      ],
    );
    return AppCard(
      onTap: onTap,
      semanticLabel: '$title. $subtitle',
      radius: AppRadius.bigCard,
      padding: EdgeInsets.zero,
      color: filled ? c.primary : c.surface,
      borderColor: filled ? Colors.transparent : c.line,
      constraints: const BoxConstraints(minHeight: _height),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.bigCard - 1),
        child: Stack(
          children: [
            if (filled)
              const Positioned(
                right: -30,
                top: -30,
                width: 120,
                height: 120,
                child: CrossWatermark(),
              ),
            // The white card carries a drawing of a monastery church, its lines
            // in the ink of the theme, standing in the card's upper right.
            if (!filled && !large)
              Positioned(
                right: -12,
                top: 6,
                height: _churchHeight,
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/images/holy-sites-church.png',
                    color: c.ink.withValues(alpha: 0.78),
                    colorBlendMode: BlendMode.srcIn,
                    fit: BoxFit.contain,
                    cacheHeight:
                        (_churchHeight * MediaQuery.devicePixelRatioOf(context))
                            .round(),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Stack(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: _innerHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // At a large text size the drawing stands above the
                        // text, not behind it.
                        if (!filled && large) ...[
                          Align(
                            alignment: Alignment.centerRight,
                            child: SizedBox(
                              width: 96,
                              child: ExcludeSemantics(
                                child: Image.asset(
                                  'assets/images/holy-sites-church.png',
                                  color: c.ink.withValues(alpha: 0.78),
                                  colorBlendMode: BlendMode.srcIn,
                                  fit: BoxFit.contain,
                                  cacheWidth:
                                      (96 *
                                              MediaQuery.devicePixelRatioOf(
                                                context,
                                              ))
                                          .round(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpace.m),
                        ],
                        if (icon case final mark?) ...[
                          ExcludeSemantics(
                            child: Icon(mark, size: 32, color: fg),
                          ),
                          const SizedBox(height: AppSpace.m),
                        ],
                        texts,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A setting that opens something: title, a muted line under it, a chevron.
/// Grows with the text; at least 62 high.
/// The daily notification's row: its name, and at the right a clock with
/// the time, which opens the time picker, then the switch, which turns it on
/// or off. Two controls, each its own button for a screen reader.
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.settings,
    required this.onToggle,
    required this.onPickTime,
  });

  final DailyNotificationSettings settings;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  void _toggle() {
    HapticFeedback.selectionClick();
    onToggle(!settings.enabled);
  }

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    final time = formatNotificationTime(settings.hour, settings.minute);
    final on = settings.enabled;
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      constraints: const BoxConstraints(minHeight: 62),
      child: Row(
        children: [
          Expanded(
            child: _TitleAndNote(
              title: 'Дневно известување',
              subtitle: on ? 'Секој ден во $time' : 'Исклучено',
            ),
          ),
          const SizedBox(width: AppSpace.s),
          Semantics(
            button: true,
            label: 'Време на известувањето: $time. Промени',
            excludeSemantics: true,
            onTap: onPickTime,
            child: Pressable(
              onTap: onPickTime,
              // 48 high to tap; the pill inside is 40.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(
                  widthFactor: 1,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: on ? c.primaryTint : c.page,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 18,
                          color: on ? c.primaryText : c.muted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          time,
                          style: uiTextStyle(
                            AppType.body,
                            weight: 700,
                            color: on ? c.primaryText : c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s),
          Semantics(
            label: 'Дневно известување',
            toggled: on,
            excludeSemantics: true,
            onTap: _toggle,
            child: Pressable(
              onTap: _toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
                child: Center(child: AppSwitchVisual(value: on)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.icon,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return AppCard(
      onTap: onTap,
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      constraints: const BoxConstraints(minHeight: 62),
      child: Row(
        children: [
          if (icon != null) ...[
            ExcludeSemantics(child: Icon(icon, size: 22, color: c.ink)),
            const SizedBox(width: AppSpace.m),
          ],
          Expanded(child: _TitleAndNote(title: title, subtitle: subtitle)),
          const SizedBox(width: AppSpace.m),
          Icon(Icons.chevron_right, size: 20, color: c.muted),
        ],
      ),
    );
  }
}

/// A setting with a switch. The whole card toggles, and a screen reader
/// announces it as a switch with its state.
class SettingsSwitchCard extends StatelessWidget {
  const SettingsSwitchCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  void toggle() {
    HapticFeedback.selectionClick();
    onChanged(!value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$title. $subtitle',
      toggled: value,
      onTap: toggle,
      excludeSemantics: true,
      child: Pressable(
        onTap: toggle,
        child: AppCard(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          constraints: const BoxConstraints(minHeight: 62),
          child: Row(
            children: [
              Expanded(child: _TitleAndNote(title: title, subtitle: subtitle)),
              const SizedBox(width: AppSpace.m),
              AppSwitchVisual(value: value),
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleAndNote extends StatelessWidget {
  const _TitleAndNote({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: uiTextStyle(AppType.body, weight: 600, color: c.ink),
        ),
        Text(subtitle, style: uiTextStyle(AppType.small, color: c.muted)),
      ],
    );
  }
}

/// The rows under ЗА АПЛИКАЦИЈАТА: the privacy policy (which App Store review
/// expects to find inside the app), the terms, the credits, the software
/// licences and the version.
class _AboutRows extends StatelessWidget {
  const _AboutRows();

  void _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LinkRow(
          title: 'Политика за приватност',
          onTap:
              () => _open(
                context,
                const LegalDocumentScreen(
                  title: 'Политика за приватност',
                  asset: kPrivacyPolicyAsset,
                ),
              ),
        ),
        const SizedBox(height: AppSpace.s),
        _LinkRow(
          title: 'Услови за користење',
          onTap:
              () => _open(
                context,
                const LegalDocumentScreen(
                  title: 'Услови за користење',
                  asset: kTermsOfServiceAsset,
                ),
              ),
        ),
        const SizedBox(height: AppSpace.s),
        _LinkRow(
          title: 'Заслуги',
          onTap: () => _open(context, const CreditsScreen()),
        ),
        const SizedBox(height: AppSpace.s),
        _LinkRow(
          title: 'Лиценци за софтвер',
          onTap:
              () => showLicensePage(
                context: context,
                applicationName: 'Кандило',
                applicationVersion: kAppVersion,
              ),
        ),
        const SizedBox(height: AppSpace.s),
        const _VersionCard(),
      ],
    );
  }
}

/// A single-line row that opens something: title and a chevron.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return AppCard(
      onTap: onTap,
      radius: AppRadius.row,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      constraints: const BoxConstraints(minHeight: 54),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: uiTextStyle(AppType.body, weight: 600, color: c.ink),
            ),
          ),
          Icon(Icons.chevron_right, size: 20, color: c.muted),
        ],
      ),
    );
  }
}

class _VersionCard extends StatelessWidget {
  const _VersionCard();

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return Semantics(
      container: true,
      label: 'Верзија $kAppVersion',
      excludeSemantics: true,
      child: AppCard(
        radius: AppRadius.row,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: const BoxConstraints(minHeight: 54),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Верзија',
                style: uiTextStyle(AppType.body, weight: 600, color: c.ink),
              ),
            ),
            Text(kAppVersion, style: uiTextStyle(AppType.body, color: c.muted)),
          ],
        ),
      ),
    );
  }
}
