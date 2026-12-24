import 'package:flutter/material.dart';

import '../services/read_aloud.dart';
import 'app_theme.dart';
import 'app_widgets.dart';

/// How a [ListenButton] is drawn, to sit with the buttons beside it.
enum ListenButtonStyle {
  /// A bordered circle, like [CircleIconButton].
  circle,

  /// A bare icon in a square, like the "Аа" and heart buttons.
  plain,
}

/// The listen button of a page: starts reading the page aloud, and while
/// the page is being read, stops it. Shown only where there is a voice and
/// reading aloud is not turned off in Пристапност.
class ListenButton extends StatelessWidget {
  const ListenButton({
    super.key,
    required this.owner,
    required this.onListen,
    this.label = 'Слушај на глас',
    this.style = ListenButtonStyle.circle,
    this.size = 48,
    this.reader,
  });

  /// What this page reads as; see [ReadAloud.speak].
  final Object owner;

  /// Starts the reading.
  final VoidCallback onListen;

  /// What a screen reader says before the reading starts.
  final String label;
  final ListenButtonStyle style;

  /// The square a [ListenButtonStyle.plain] button takes.
  final double size;

  /// The app's reader unless a test gives another.
  final ReadAloud? reader;

  @override
  Widget build(BuildContext context) {
    final reader = this.reader ?? ReadAloud.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([reader, reader.enabled]),
      builder: (context, _) {
        if (!reader.showsButtons) return const SizedBox.shrink();
        final reading = reader.isReading(owner);
        final c = context.colors;
        final icon = reading ? Icons.stop_rounded : Icons.headphones_outlined;
        final onTap = reading ? reader.stop : onListen;
        final semantics = reading ? 'Запри го читањето на глас' : label;
        if (style == ListenButtonStyle.circle && !reading) {
          return CircleIconButton(icon: icon, label: semantics, onTap: onTap);
        }
        final Widget glyph;
        if (reading) {
          glyph = Container(
            width: AppSize.circleButton,
            height: AppSize.circleButton,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.primary),
            child: Icon(icon, size: 24, color: c.onPrimary),
          );
        } else {
          glyph = Icon(icon, size: 22, color: c.ink);
        }
        final side = style == ListenButtonStyle.circle ? 48.0 : size;
        return Tooltip(
          message: semantics,
          child: Semantics(
            button: true,
            label: semantics,
            excludeSemantics: true,
            onTap: onTap,
            child: Pressable(
              onTap: onTap,
              scale: 0.9,
              child: SizedBox(
                width: side,
                height: side,
                child: Center(child: glyph),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The bar of a page being read aloud: the speed, the utterance before,
/// pause and go on, the next one, and stop. It docks beneath the reading area
/// so it never covers the text being read, and is there only while [owner] is
/// being read.
class ReadAloudBar extends StatelessWidget {
  const ReadAloudBar({
    super.key,
    required this.owner,
    this.reader,
    this.bottomSafeArea = false,
  });

  final Object owner;

  /// The app's reader unless a test gives another.
  final ReadAloud? reader;

  /// Whether to pad for the system bottom inset (for pages without a tab bar).
  final bool bottomSafeArea;

  @override
  Widget build(BuildContext context) {
    final reader = this.reader ?? ReadAloud.instance;
    return ListenableBuilder(
      listenable: reader,
      builder: (context, _) {
        final shown = reader.isReading(owner);
        return AnimatedSwitcher(
          duration: AppMotion.of(context, AppMotion.press),
          switchInCurve: AppMotion.ease,
          switchOutCurve: AppMotion.ease,
          transitionBuilder:
              (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.3),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
          child:
              shown
                  ? _Bar(
                    key: const ValueKey('bar'),
                    reader: reader,
                    bottomSafeArea: bottomSafeArea,
                  )
                  : const SizedBox.shrink(key: ValueKey('none')),
        );
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    super.key,
    required this.reader,
    required this.bottomSafeArea,
  });

  final ReadAloud reader;
  final bool bottomSafeArea;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final playing = reader.state == ReadAloudState.playing;
    final at = reader.index ?? 0;
    final count = reader.items.length;
    final bottomInset =
        bottomSafeArea ? MediaQuery.paddingOf(context).bottom : 0.0;
    return Semantics(
      container: true,
      label: 'Читање на глас, ${at + 1} од $count',
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: c.page,
          border: Border(top: BorderSide(color: c.line)),
        ),
        padding: EdgeInsets.fromLTRB(
          kPageMargin,
          AppSpace.s,
          kPageMargin,
          AppSpace.m + bottomInset,
        ),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: c.line),
            boxShadow: [
              BoxShadow(
                color: c.ink.withValues(alpha: 0.12),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SpeedButton(reader: reader),
              _BarIcon(
                icon: Icons.skip_previous_rounded,
                label: 'Претходно',
                onTap: reader.previous,
              ),
              const SizedBox(width: 4),
              _PlayPause(
                playing: playing,
                onTap: playing ? reader.pause : reader.resume,
              ),
              const SizedBox(width: 4),
              _BarIcon(
                icon: Icons.skip_next_rounded,
                label: 'Следно',
                onTap: reader.next,
              ),
              _BarIcon(
                icon: Icons.stop_rounded,
                label: 'Запри го читањето',
                onTap: reader.stop,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarIcon extends StatelessWidget {
  const _BarIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Pressable(
          onTap: onTap,
          scale: 0.9,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, size: 26, color: context.colors.ink),
          ),
        ),
      ),
    );
  }
}

class _PlayPause extends StatelessWidget {
  const _PlayPause({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = playing ? 'Паузирај' : 'Продолжи';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Pressable(
          onTap: onTap,
          scale: 0.92,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.primary),
            child: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 30,
              color: c.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// "1×": the speed, a tap moving to the next.
class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.reader});

  final ReadAloud reader;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rate = reader.rate;
    final text =
        '${rate == rate.roundToDouble() ? rate.toStringAsFixed(0) : rate.toString().replaceAll('.', ',')}×';
    final label = 'Брзина на читање: ${ReadAloud.speedName(rate)}';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        hint: 'Допрете за друга брзина',
        excludeSemantics: true,
        onTap: reader.cycleRate,
        child: Pressable(
          onTap: reader.cycleRate,
          scale: 0.9,
          child: Container(
            constraints: const BoxConstraints(minWidth: 52, minHeight: 48),
            alignment: Alignment.center,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: c.chip,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                text,
                maxLines: 1,
                style: uiTextStyle(AppType.small, weight: 700, color: c.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
