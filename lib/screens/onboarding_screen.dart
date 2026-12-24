import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_features.dart';
import '../services/app_preferences.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../theme/entrances.dart';
import '../theme/readable_width.dart';
import '../theme/word_fit_text.dart';

const Color _deepRed = Color(0xFF2A0506);
const Color _pinkText = Color(0xFFFFD9D6);
const Color _softWhite = Color(0xFFF6E7E5);
const Color _cinnabar = Color(0xFFC3060C);

/// The hours offered for the daily notification.
const List<int> kOnboardingHours = [7, 8, 9, 10];

/// The first-run welcome: three full-screen steps over the icon of the
/// Theotokos. What the app is; what is in it and that it works offline; and
/// the one thing it asks for, a daily notification, after saying what it is
/// for.
///
/// "Вклучи известувања" asks the OS for permission, and only if it is given
/// saves the chosen hour as the daily notification, switched on, and
/// schedules it. Refused, the notification stays off (the hour is still kept)
/// and the app opens all the same. "Прескокни" and "Не сега" open the app
/// without asking for anything.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onDone,
    @visibleForTesting this.requestPermission,
    @visibleForTesting this.schedule,
  });

  final VoidCallback onDone;

  /// Asks the OS for notification permission; the real one when null.
  final Future<bool> Function()? requestPermission;

  /// Schedules the daily notification; the real one when null.
  final Future<void> Function()? schedule;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _lastStep = 2;

  int _step = 0;
  int _hour = 9;
  bool _busy = false;

  Future<void> _finish({required bool notifications}) async {
    if (_busy) return;
    setState(() => _busy = true);
    if (notifications) {
      final granted =
          await (widget.requestPermission ??
              NotificationService.ensurePermission)();
      final settings = await AppPreferences.loadNotificationSettings();
      await AppPreferences.saveNotificationSettings(
        settings.copyWith(enabled: granted, hour: _hour, minute: 0),
      );
      if (granted) {
        await (widget.schedule ?? NotificationService.scheduleDaily)();
      }
    }
    await AppPreferences.setOnboarded();
    widget.onDone();
  }

  void _next() => setState(() => _step = math.min(_lastStep, _step + 1));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final reduced = AppMotion.reduced(context);
    final last = _step == _lastStep;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: _step == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _step -= 1);
        },
        child: Scaffold(
        backgroundColor: _deepRed,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // The icon, over the top 640 of an 844 screen.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: size.height * 640 / 844,
              child: ClipRect(
                child: ExcludeSemantics(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: reduced ? 1.0 : 1.08, end: 1.0),
                    duration:
                        reduced ? Duration.zero : const Duration(seconds: 9),
                    curve: Curves.easeOut,
                    builder:
                        (context, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                    child: Image.asset(
                      'assets/images/onboarding-icon.jpg',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0.4, -0.2),
                      errorBuilder:
                          (context, error, stack) =>
                              const ColoredBox(color: _deepRed),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        _deepRed,
                        _deepRed,
                        Color(0xDB2A0506),
                        Color(0x332A0506),
                        Color(0x002A0506),
                        Color(0x732A0506),
                      ],
                      stops: [0, 0.24, 0.40, 0.62, 0.80, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: padding.top + 15,
              left: 0,
              right: 0,
              child: Center(
                child: PopIn(
                  delay: const Duration(milliseconds: 150),
                  duration: const Duration(milliseconds: 1100),
                  from: 0.6,
                  rotateFrom: -math.pi / 4,
                  curve: const Cubic(.2, .9, .3, 1.2),
                  child: Image.asset(
                    'assets/images/cross-white.png',
                    width: 64,
                    height: 64,
                    semanticLabel: 'Вељушки крст',
                  ),
                ),
              ),
            ),
            // Below the cross, which stays where it is. The step's text scrolls
            // in the space above the buttons, which stay in view at any text
            // size, and nothing scrolls up under the cross.
            Positioned.fill(
              child: SafeArea(
                top: false,
                child: ReadableWidth(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(28, padding.top + 91, 28, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: LayoutBuilder(
                            builder:
                                (context, box) => SingleChildScrollView(
                                  // A new scroll position for each step.
                                  key: ValueKey(_step),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: box.maxHeight,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        KeyedSubtree(
                                          key: ValueKey(_step),
                                          child: switch (_step) {
                                            0 => const _WelcomeStep(),
                                            1 => const _ContentsStep(),
                                            _ => _NotificationStep(
                                              hour: _hour,
                                              onHour:
                                                  (h) =>
                                                      setState(() => _hour = h),
                                            ),
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                          ),
                        ),
                        _Dots(step: _step),
                        const SizedBox(height: 20),
                        PillButton(
                          tone: PillTone.onDark,
                          label: last ? 'Вклучи известувања' : 'Продолжи',
                          onPressed:
                              _busy
                                  ? null
                                  : last
                                  ? () => _finish(notifications: true)
                                  : _next,
                        ),
                        const SizedBox(height: AppSpace.s),
                        TextButton(
                          onPressed:
                              _busy
                                  ? null
                                  : () => _finish(notifications: false),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: Text(
                            last ? 'Не сега' : 'Прескокни',
                            style: uiTextStyle(
                              AppType.body,
                              weight: 500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

TextStyle _serif(double size, {double height = 1.15}) => appTextStyle(
  family: fontSerif,
  size: size,
  weight: 700,
  height: height,
  color: Colors.white,
);

Duration _ms(int ms) => Duration(milliseconds: ms);

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RiseIn(
            delay: _ms(450),
            duration: AppMotion.entrance,
            child: Text(
              'ДОБРЕДОЈДОВТЕ',
              style: uiTextStyle(
                AppType.caption,
                weight: 600,
                letterSpacing: 1.6,
                color: _pinkText,
              ),
            ),
          ),
          const SizedBox(height: 12),
          RiseIn(
            delay: _ms(600),
            duration: AppMotion.entrance,
            child: Semantics(
              header: true,
              child: WordFitText(
                'Кандило',
                style: _serif(AppType.hero, height: 1.12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          RiseIn(
            delay: _ms(750),
            duration: AppMotion.entrance,
            child: Text(
              'Календарот на Македонската Православна Црква, секогаш со вас.',
              style: uiTextStyle(
                AppType.lead - 1,
                height: 1.55,
                color: _softWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContentsStep extends StatelessWidget {
  const _ContentsStep();

  @override
  Widget build(BuildContext context) {
    final rows = <(IconData, String, String)>[
      (
        Icons.calendar_today_outlined,
        'Денот во Црквата',
        'Празник, пост, читања и светители',
      ),
      kBibleTabVisible
          ? (
            Icons.menu_book_outlined,
            'Свето Писмо и молитвеник',
            'Продолжете каде што застанавте',
          )
          : (Icons.menu_book_outlined, 'Молитвеник', 'Молитви за секој ден'),
      kSaintsTabVisible
          ? (
            Icons.place_outlined,
            'Светители и светињи',
            'Житија и мапа на манастирите и црквите',
          )
          : (Icons.place_outlined, 'Светињи', 'Мапа на манастирите и црквите'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RiseIn(
            child: Semantics(
              header: true,
              child: WordFitText(
                'Сè на едно место, и без интернет',
                style: _serif(30),
              ),
            ),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < rows.length; i++) ...[
            RiseIn(
              delay: _ms(120 * (i + 1)),
              child: _InfoRow(
                icon: rows[i].$1,
                title: rows[i].$2,
                text: rows[i].$3,
              ),
            ),
            if (i < rows.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadius.bigCard - 6),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: Icon(icon, size: 22, color: _cinnabar),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WordFitText(
                    title,
                    style: uiTextStyle(
                      AppType.lead - 1,
                      weight: 600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    text,
                    style: uiTextStyle(14, height: 1.45, color: _softWhite),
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

class _NotificationStep extends StatelessWidget {
  const _NotificationStep({required this.hour, required this.onHour});

  final int hour;
  final ValueChanged<int> onHour;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        children: [
          const _Bell(),
          const SizedBox(height: 22),
          RiseIn(
            delay: _ms(150),
            child: Semantics(
              header: true,
              child: WordFitText(
                'Секое утро, денот во Црквата',
                textAlign: TextAlign.center,
                style: _serif(30, height: 1.18),
              ),
            ),
          ),
          const SizedBox(height: 10),
          RiseIn(
            delay: _ms(250),
            child: Text(
              'Едно известување дневно: празникот, светителите и постот. '
              'Без реклами и без други пораки.',
              textAlign: TextAlign.center,
              style: uiTextStyle(
                AppType.lead - 1,
                height: 1.55,
                color: _softWhite,
              ),
            ),
          ),
          const SizedBox(height: 20),
          RiseIn(
            delay: _ms(350),
            child: Text(
              'Во колку часот?',
              style: uiTextStyle(AppType.small, weight: 600, color: _pinkText),
            ),
          ),
          const SizedBox(height: 10),
          RiseIn(
            delay: _ms(420),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final h in kOnboardingHours)
                  AppChip(
                    onDark: true,
                    minWidth: 70,
                    label: '${h.toString().padLeft(2, '0')}:00',
                    selected: h == hour,
                    onTap: () => onHour(h),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The bell in a white circle with two rings that swell and fade, and a sway
/// of the bell a moment after it appears. Still when the phone asks for no
/// motion.
class _Bell extends StatefulWidget {
  const _Bell();

  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !AppMotion.reduced(context)) {
      _started = true;
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return ExcludeSemantics(
      child: PopIn(
        duration: _ms(600),
        child: SizedBox(
          width: 112,
          height: 112,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!reduced)
                for (final offset in const [0.0, 0.5])
                  AnimatedBuilder(
                    animation: _loop,
                    builder: (context, _) {
                      final t = (_loop.value + offset) % 1;
                      return Opacity(
                        opacity: 0.6 * (1 - t),
                        child: Transform.scale(
                          scale: 0.7 + t,
                          child: Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child:
                    reduced
                        ? const Icon(
                          Icons.notifications_none_outlined,
                          size: 40,
                          color: _cinnabar,
                        )
                        : TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: _ms(3700),
                          builder: (context, t, child) {
                            // Quiet for half a second, then two shakes that
                            // die away.
                            final local = (t * 3.7 - 0.5) / 1.6;
                            final phase = local % 1;
                            final angle =
                                local < 0 || local > 2
                                    ? 0.0
                                    : -0.21 *
                                        math.sin(phase * math.pi * 4) *
                                        (1 - phase);
                            return Transform.rotate(
                              angle: angle,
                              alignment: const Alignment(0, -0.75),
                              child: child,
                            );
                          },
                          child: const Icon(
                            Icons.notifications_none_outlined,
                            size: 40,
                            color: _cinnabar,
                          ),
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three progress dots; the active one is a 26-wide bar.
class _Dots extends StatelessWidget {
  const _Dots({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Чекор ${step + 1} од 3',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: AnimatedContainer(
                duration: AppMotion.of(context, _ms(450)),
                curve: const Cubic(.3, 1.3, .5, 1),
                width: i == step ? 26 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color:
                      i == step
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
