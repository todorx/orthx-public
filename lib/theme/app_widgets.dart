import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../shell_scope.dart';
import 'app_theme.dart';
import 'word_fit_text.dart';

/// The shared widgets of the "Киновар" design. Screens are built out of
/// these rather than out of ad-hoc containers, so a card or a button looks the
/// same on every page.

/// Scales its child down a little while pressed, over 200 ms. The caller owns
/// the semantics.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = 0.97,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Size while the finger is down.
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: widget.onTap,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: AppMotion.of(context, AppMotion.press),
        curve: AppMotion.ease,
        child: widget.child,
      ),
    );
  }
}

/// A white surface with a 1px line and rounded corners; tappable when
/// [onTap] is given, then read by a screen reader as one button.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpace.l),
    this.radius = AppRadius.card,
    this.color,
    this.borderColor,
    this.semanticLabel,
    this.constraints,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Fill; the surface colour when null.
  final Color? color;

  /// Border; the line colour when null, and none at all when transparent.
  final Color? borderColor;

  /// What a screen reader says instead of reading the texts inside.
  final String? semanticLabel;

  /// A floor for the card's size. Cards grow with their text; never give them
  /// a fixed height.
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    final box = Container(
      constraints: constraints,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.line),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Pressable(
      onTap: onTap,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          label: semanticLabel,
          excludeSemantics: semanticLabel != null,
          onTap: onTap,
          child: box,
        ),
      ),
    );
  }
}

/// A small uppercase heading over a group of cards: 13 px, weight 600,
/// letter-spacing 1.2, muted. Pass the text already in capitals.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: uiTextStyle(
          AppType.small,
          weight: 600,
          letterSpacing: 1.2,
          color: manuscriptOf(context).muted,
        ),
      ),
    );
  }
}

/// How a [PillButton] is filled.
enum PillTone {
  /// Red fill, white text.
  primary,

  /// White surface, hairline border, ink text.
  secondary,

  /// White fill with dark-red text, for use over a photograph or the red card.
  onDark,
}

/// A fully round button, 58 high: the primary action of a page.
class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = PillTone.primary,
    this.icon,
    this.expand = true,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final PillTone tone;
  final IconData? icon;

  /// Fill the available width (the default) or hug the label.
  final bool expand;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    final (fill, text, border) = switch (widget.tone) {
      PillTone.primary => (
        _down ? c.primaryPressed : c.primary,
        c.onPrimary,
        Colors.transparent,
      ),
      PillTone.secondary => (c.surface, c.ink, c.lineStrong),
      PillTone.onDark => (
        _down ? const Color(0xFFF6E7E5) : Colors.white,
        const Color(0xFFA80509),
        Colors.transparent,
      ),
    };
    final enabled = widget.onPressed != null;
    // Wraps between words and grows the button; a long label shrinks rather
    // than being cut ("Вклучи известувања" at a large text size).
    final label = WordFitText(
      widget.label,
      textAlign: TextAlign.center,
      style: uiTextStyle(AppType.lead, weight: 700, color: text),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.onPressed,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        child: AnimatedScale(
          scale: _down ? 0.98 : 1,
          duration: AppMotion.of(context, AppMotion.press),
          curve: AppMotion.ease,
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.press),
              curve: AppMotion.ease,
              constraints: const BoxConstraints(
                minHeight: AppSize.primaryButton,
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: border),
              ),
              child: Row(
                mainAxisSize:
                    widget.expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 22, color: text),
                    const SizedBox(width: AppSpace.s),
                  ],
                  Flexible(child: label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 46 px round icon button with a hairline border. [label] is what a
/// screen reader and the long-press tooltip say; an icon alone says nothing.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = AppSize.circleButton,
    this.iconSize = 22,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Pressable(
          onTap: onTap,
          scale: 0.92,
          // The circle is 46; the area that takes the tap is 48, the least
          // Android asks for.
          child: SizedBox(
            width: math.max(size, kMinInteractiveDimension),
            height: math.max(size, kMinInteractiveDimension),
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.surface,
                  border: Border.all(color: c.line),
                ),
                child: Icon(icon, size: iconSize, color: iconColor ?? c.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The gear that leads to the Откриј tab, where the settings are. Does nothing
/// outside the app shell.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, this.onTap});

  /// Overrides the jump to the Откриј tab.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return CircleIconButton(
      icon: Icons.settings_outlined,
      label: 'Поставувања',
      onTap: onTap ?? () => ShellScope.openDiscover(context),
    );
  }
}

/// The compact top bar of a pushed page: a round back button on the left, the
/// page's name in the serif, and optionally a button on the right. Tabs have
/// no such bar; only the pages opened over them do.
class PageTopBar extends StatelessWidget {
  const PageTopBar({
    super.key,
    required this.onBack,
    this.title,
    this.backLabel = 'Назад',
    this.trailing,
  });

  final VoidCallback onBack;

  /// The page's name; left out where the page's own heading is just below.
  final String? title;

  /// What a screen reader says of the back button.
  final String backLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    // The buttons' touch area is 48 around a 46 circle.
    const inset = kPageMargin - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(inset, AppSpace.s, inset, AppSpace.s),
      child: Row(
        children: [
          CircleIconButton(
            icon: Icons.arrow_back,
            label: backLabel,
            onTap: onBack,
          ),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child:
                title == null
                    ? const SizedBox.shrink()
                    : Semantics(
                      header: true,
                      child: Text(
                        title!,
                        style: headingTextStyle(22, height: 1.2, color: c.ink),
                      ),
                    ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpace.s),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// A pill-shaped search field on the chips' ground, with a clear button once
/// something is typed.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.hint,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final String hint;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.only(left: AppSpace.l),
      decoration: BoxDecoration(
        color: c.chip,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Icons.search, size: 22, color: c.muted),
          ),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              // When the field is empty, InputDecorator already exposes
              // hintText as its semantic label; once text is entered, the hint
              // hides, so we keep the label attached for screen readers.
              builder:
                  (context, value, child) => Semantics(
                    label: value.text.isEmpty ? null : hint,
                    child: child,
                  ),
              child: TextField(
                controller: controller,
                autofocus: autofocus,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: uiTextStyle(AppType.body, color: c.ink),
                cursorColor: c.primary,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  // Makes the field itself, not only its pill, 48 high.
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  hintText: hint,
                  hintStyle: uiTextStyle(AppType.body, color: c.muted),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder:
                (context, value, _) =>
                    value.text.isEmpty
                        ? const SizedBox(width: AppSpace.l)
                        : Semantics(
                          button: true,
                          label: 'Исчисти',
                          excludeSemantics: true,
                          onTap: onClear,
                          child: Pressable(
                            onTap: onClear,
                            scale: 0.9,
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.close,
                                size: 20,
                                color: c.muted,
                              ),
                            ),
                          ),
                        ),
          ),
        ],
      ),
    );
  }
}

/// A pill that is either selected or not: ink fill when selected, a hairline
/// outline when not. At least 44 high. [onDark] is for use over a photograph.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onDark = false,
    this.minWidth = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool onDark;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    final Color fill;
    final Color text;
    final Color border;
    if (onDark) {
      fill = selected ? Colors.white : Colors.transparent;
      text = selected ? const Color(0xFFA80509) : Colors.white;
      border = Colors.white;
    } else {
      fill = selected ? c.ink : c.surface;
      text = selected ? c.page : c.ink;
      border = selected ? c.ink : c.lineStrong;
    }
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        child: AnimatedScale(
          scale: onDark && selected ? 1.06 : 1,
          duration: AppMotion.of(context, AppMotion.press),
          curve: AppMotion.pop,
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.press),
            curve: AppMotion.ease,
            constraints: BoxConstraints(
              minHeight: AppSize.touch,
              minWidth: minWidth,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl - 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: border),
            ),
            child: Text(
              label,
              style: uiTextStyle(AppType.body, weight: 600, color: text),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded bottom sheet with a grab handle, rising over 450 ms. [builder]
/// returns the content; it scrolls when the text is large. Resolves with what
/// the sheet pops with.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    // The route is transparent and the surface is painted in the builder, from
    // the sheet's own context, so a theme switched inside the sheet (the
    // accessibility one) repaints it with its content. The scrim is black in
    // both themes for the same reason: it is not read from a theme.
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.of(context, AppMotion.sheet),
      reverseDuration: AppMotion.of(context, AppMotion.sheet),
      curve: AppMotion.ease,
      reverseCurve: AppMotion.ease.flipped,
    ),
    builder: (sheetContext) {
      final c = manuscriptOf(sheetContext);
      return Material(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.hero),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              kPageMargin,
              AppSpace.m,
              kPageMargin,
              AppSpace.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.lineStrong,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.l),
                builder(sheetContext),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A pill switch, 50 x 30, whose knob slides over 200 ms. Pure paint: wrap it
/// in something that carries the semantics and the tap.
class AppSwitchVisual extends StatelessWidget {
  const AppSwitchVisual({super.key, required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.press),
        curve: AppMotion.ease,
        width: 50,
        height: 30,
        decoration: BoxDecoration(
          color: value ? c.primary : c.lineStrong,
          borderRadius: BorderRadius.circular(15),
        ),
        child: AnimatedAlign(
          duration: AppMotion.of(context, AppMotion.press),
          curve: AppMotion.ease,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                // A floating control: the one place a shadow is used.
                boxShadow: [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
