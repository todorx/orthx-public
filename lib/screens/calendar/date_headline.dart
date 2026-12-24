import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/calendar.dart';
import '../../services/read_aloud.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';
import '../../theme/read_aloud_controls.dart';
import '../../theme/word_fit_text.dart';
import '../accessibility.dart';
import 'day_text.dart';

/// A swipe anywhere on the page turns it: left for the next, right for the
/// one before. Used for the day on the Денес tab and for the month on the
/// Календар tab.
class DaySwipe extends StatelessWidget {
  const DaySwipe({
    super.key,
    required this.onPrev,
    required this.onNext,
    required this.child,
  });

  final VoidCallback onPrev;
  final VoidCallback onNext;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    double dragDx = 0;
    return GestureDetector(
      onHorizontalDragUpdate: (details) => dragDx += details.delta.dx,
      onHorizontalDragCancel: () => dragDx = 0,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -300 || dragDx < -60) {
          onNext();
        } else if (velocity > 300 || dragDx > 60) {
          onPrev();
        }
        dragDx = 0;
      },
      child: child,
    );
  }
}

/// The head of the Денес tab: the weekday in small capitals over the date
/// set large in the serif; tapping the date opens the date picker. Off today
/// a "Денес" chip leads back, and the gear opens the settings.
class DayHeader extends StatelessWidget {
  const DayHeader({
    super.key,
    required this.date,
    required this.today,
    required this.onPickDate,
    required this.onToday,
    this.listenOwner,
    this.onListen,
  });

  /// What the day reads as, and what starts the reading; the listen button
  /// beside the accessibility button is there when both are given and read
  /// aloud is on.
  final Object? listenOwner;
  final VoidCallback? onListen;

  final DateTime date;

  /// The current day, which decides whether the year is shown and whether the
  /// "Денес" chip is.
  final DateTime today;
  final VoidCallback onPickDate;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final showYear = date.year != today.year;
    final dateText =
        showYear ? '${dayAndMonth(date)} ${date.year}' : dayAndMonth(date);
    final weekday = weekdayNameOf(date).toUpperCase();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Избери датум, $weekday $dateText',
              excludeSemantics: true,
              onTap: onPickDate,
              child: Pressable(
                onTap: onPickDate,
                scale: 0.98,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        weekday,
                        style: uiTextStyle(
                          AppType.small,
                          weight: 600,
                          letterSpacing: 1.2,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // The chip and buttons beside it leave the date little
                      // room; a word may not break, so the type shrinks.
                      WordFitText(
                        dateText,
                        style: headingTextStyle(
                          AppType.display,
                          height: 1.1,
                          color: c.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!sameDay(date, today)) ...[
          const SizedBox(width: AppSpace.s),
          AppChip(label: 'Денес', selected: false, onTap: onToday),
        ],
        if (listenOwner != null && onListen != null)
          ListenableBuilder(
            listenable: Listenable.merge([
              ReadAloud.instance,
              ReadAloud.instance.enabled,
            ]),
            builder:
                (context, _) =>
                    ReadAloud.instance.showsButtons
                        ? Padding(
                          padding: const EdgeInsets.only(left: AppSpace.s),
                          child: ListenButton(
                            owner: listenOwner!,
                            label: 'Слушај го денешниот ден на глас',
                            onListen: onListen!,
                          ),
                        )
                        : const SizedBox.shrink(),
          ),
        const SizedBox(width: AppSpace.s),
        const AccessibilityButton(),
      ],
    );
  }
}

/// The seven days, Monday to Sunday, of the week the selected day is in, as
/// pills: weekday, number, and a dot under a fast day. The selected day is
/// filled red.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.selected,
    required this.stateFor,
    required this.onSelect,
  });

  final DateTime selected;

  /// The calendar state of a day of the week.
  final DailyCalendarState Function(DateTime date) stateFor;
  final ValueChanged<DateTime> onSelect;

  /// The Monday of the week [date] is in.
  static DateTime mondayOf(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday - 1));

  @override
  Widget build(BuildContext context) {
    final monday = mondayOf(selected);
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: _WeekDay(
              date: DateTime(monday.year, monday.month, monday.day + i),
              isSelected: sameDay(
                DateTime(monday.year, monday.month, monday.day + i),
                selected,
              ),
              stateFor: stateFor,
              onSelect: (date) {
                if (!sameDay(date, selected)) HapticFeedback.selectionClick();
                onSelect(date);
              },
            ),
          ),
      ],
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.date,
    required this.isSelected,
    required this.stateFor,
    required this.onSelect,
  });

  final DateTime date;
  final bool isSelected;
  final DailyCalendarState Function(DateTime date) stateFor;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = stateFor(date);
    final fast = state.fastType != FastType.noFast;
    final fg = isSelected ? c.onPrimary : c.ink;
    final dot = isSelected ? c.onPrimary : c.primary;
    return Semantics(
      button: true,
      selected: isSelected,
      label: dayLabel(date, state),
      excludeSemantics: true,
      onTap: () => onSelect(date),
      child: Pressable(
        onTap: () => onSelect(date),
        child: Center(
          child: Container(
            width: 48,
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? c.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekdayAbbreviationOf(date),
                    maxLines: 1,
                    style: uiTextStyle(
                      11,
                      weight: 600,
                      color: fg.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${date.day}',
                    style: uiTextStyle(17, weight: 600, color: fg),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: fast ? dot : Colors.transparent,
                    ),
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
