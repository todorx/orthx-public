import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// One destination of the [AppTabBar].
class AppTab {
  const AppTab({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// The bottom navigation: a white bar with a hairline above it, five outline
/// icons with labels, and a tinted pill that slides under the selected one
/// with a springy curve. The selected icon grows a little. A screen reader is
/// told which tab is selected.
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onSelected,
  });

  final List<AppTab> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  static const double _pillWidth = 56;
  static const double _pillHeight = 34;
  static const double _pillTop = 9;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    // 64 of bar plus whatever the phone keeps for its home indicator, and at
    // least 24, which makes the 88 of the design on a phone without one.
    final bottom = math.max(MediaQuery.paddingOf(context).bottom, 24.0);
    return MediaQuery.withClampedTextScaling(
      // The labels sit in a fifth of the width each; past this they would
      // not fit, and the bar is not reading text.
      maxScaleFactor: 1.2,
      child: Semantics(
        container: true,
        label: 'Главна навигација',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: bottom),
            child: Material(
              type: MaterialType.transparency,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSize.tabBarContent,
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final tabWidth = box.maxWidth / tabs.length;
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: AppMotion.of(context, AppMotion.tab),
                          curve: AppMotion.spring,
                          top: _pillTop,
                          left:
                              currentIndex * tabWidth +
                              (tabWidth - _pillWidth) / 2,
                          width: _pillWidth,
                          height: _pillHeight,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: c.primaryTint,
                              borderRadius: BorderRadius.circular(
                                _pillHeight / 2,
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < tabs.length; i++)
                              Expanded(
                                child: _TabButton(
                                  tab: tabs[i],
                                  selected: i == currentIndex,
                                  onTap: () {
                                    if (i != currentIndex) {
                                      HapticFeedback.selectionClick();
                                    }
                                    onSelected(i);
                                  },
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = manuscriptOf(context);
    final color = selected ? c.primaryText : c.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        radius: 40,
        child: Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: AppMotion.of(
                  context,
                  const Duration(milliseconds: 450),
                ),
                curve: AppMotion.pop,
                child: AnimatedTheme(
                  data: Theme.of(context),
                  duration: Duration.zero,
                  child: Icon(tab.icon, size: 24, color: color),
                ),
              ),
              const SizedBox(height: 6),
              AnimatedDefaultTextStyle(
                duration: AppMotion.of(
                  context,
                  const Duration(milliseconds: 300),
                ),
                style: uiTextStyle(AppType.caption, weight: 600, color: color),
                // A label that is too wide for its fifth of the bar shrinks to
                // fit; faded, "Календар" read as "Календа".
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tab.label, maxLines: 1, softWrap: false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
