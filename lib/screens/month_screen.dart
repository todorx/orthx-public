import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/calendar.dart';
import '../shell_scope.dart';
import '../theme/app_theme.dart';
import '../theme/app_widgets.dart';
import '../theme/typikon_sign.dart';
import '../theme/word_fit_text.dart';
import '../viewmodels/pravoslaven_viewmodel.dart';
import 'calendar/date_headline.dart' show DaySwipe;
import 'calendar/day_text.dart';
import 'calendar/row_card.dart';

/// The Календар tab: a month at a glance. A white card holds the grid; under
/// each day a mark says how the day is fasted and a red bold number says it
/// has a feast; below it, what comes up next. Tapping a day selects it and
/// opens it on the Денес tab.
///
/// The marks follow the rule kept in the world, or the monastic rule when that
/// setting is on. The monastic rule needs the lectionary's day, so the month
/// is loaded once from the view model; the rule kept in the world shows until
/// it arrives.
class MonthScreen extends StatefulWidget {
  const MonthScreen({super.key, required this.viewModel, this.now});

  final PravoslavenViewModel viewModel;

  /// The current time, for tests; the clock otherwise.
  final DateTime? now;

  @override
  State<MonthScreen> createState() => _MonthScreenState();
}

/// The first and last year the app's calendar is right for.
const int _firstYear = 1901;
const int _lastYear = 2099;

/// What the grid needs of one month, worked out once.
class _MonthData {
  _MonthData(this.month, [List<DailyCalendarState>? given]) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      final date = DateTime(month.year, month.month, d);
      final state = given?[d - 1] ?? layState(date);
      states.add(state);
      if (state.feastName != null) hasFeast = true;
      if (state.fastType != FastType.noFast) fasts.add(state.fastType);
    }
  }

  final DateTime month;
  final List<DailyCalendarState> states = [];
  final Set<FastType> fasts = {};
  bool hasFeast = false;

  /// Empty cells before the 1st, Monday first.
  int get offset => month.weekday - 1;
  int get dayCount => states.length;
  int get rows => ((offset + dayCount) / 7).ceil();
}

/// One of the "НАСКОРО" cards.
class _Upcoming {
  const _Upcoming({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.isFast,
  });

  final DateTime date;
  final String title;
  final String subtitle;
  final bool isFast;
}

class _MonthScreenState extends State<MonthScreen> {
  late DateTime _month = _firstOf(widget.viewModel.selectedDate);
  late int _seenSelectedMonth = _monthKey(widget.viewModel.selectedDate);
  final Map<int, _MonthData> _data = {};
  final Map<int, _MonthData> _monasticData = {};
  final Set<int> _monasticLoading = {};
  (int, List<_Upcoming>)? _upcoming;

  static DateTime _firstOf(DateTime date) => DateTime(date.year, date.month);
  static int _monthKey(DateTime date) => date.year * 100 + date.month;

  DateTime get _today {
    final now = widget.now ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onViewModel);
  }

  @override
  void didUpdateWidget(MonthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_onViewModel);
      widget.viewModel.addListener(_onViewModel);
      _monasticData.clear();
      _monasticLoading.clear();
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModel);
    super.dispose();
  }

  /// When another tab moves the selected day into a different month, the grid
  /// follows; browsing months here is otherwise left alone.
  void _onViewModel() {
    final key = _monthKey(widget.viewModel.selectedDate);
    if (key == _seenSelectedMonth) return;
    _seenSelectedMonth = key;
    setState(() => _month = _firstOf(widget.viewModel.selectedDate));
  }

  bool get _canGoBack => _month.year > _firstYear || _month.month > 1;
  bool get _canGoForward => _month.year < _lastYear || _month.month < 12;

  void _shift(int months) {
    final next = DateTime(_month.year, _month.month + months);
    if (next.year < _firstYear || next.year > _lastYear) return;
    HapticFeedback.selectionClick();
    setState(() => _month = next);
  }

  _MonthData _dataFor(DateTime month) {
    final key = _monthKey(month);
    if (widget.viewModel.monasticFasting) {
      final known = _monasticData[key];
      if (known != null) return known;
      if (_monasticLoading.add(key)) {
        final viewModel = widget.viewModel;
        viewModel.monasticMonth(month).then((states) {
          _monasticLoading.remove(key);
          if (!mounted || viewModel != widget.viewModel) return;
          setState(() => _monasticData[key] = _MonthData(month, states));
        });
      }
    }
    return _data.putIfAbsent(key, () => _MonthData(month));
  }

  void _open(BuildContext context, DateTime date) {
    widget.viewModel.selectDate(date);
    ShellScope.openToday(context);
  }

  /// The next four days with a feast heading, and the first day of a long fast
  /// that falls before the fourth of them.
  List<_Upcoming> _upcomingFrom(DateTime start) {
    final key = start.year * 10000 + start.month * 100 + start.day;
    final known = _upcoming;
    if (known != null && known.$1 == key) return known.$2;

    final items = <_Upcoming>[];
    var feasts = 0;
    var previousFast =
        layState(DateTime(start.year, start.month, start.day - 1)).fastName;
    for (var i = 0; i < 400 && feasts < 4; i++) {
      final date = DateTime(start.year, start.month, start.day + i);
      if (date.year > _lastYear) break;
      final state = layState(date);
      if (isLongFast(state.fastName) && state.fastName != previousFast) {
        items.add(_fastStart(date, state.fastName));
      }
      previousFast = state.fastName;
      final feast = state.feastName;
      if (feast != null) {
        feasts++;
        items.add(_feast(date, feast));
      }
    }
    _upcoming = (key, items);
    return items;
  }

  _Upcoming _feast(DateTime date, String name) {
    // "Собор на Свети Архангел Михаил (Аранѓеловден)": the name, and the
    // folk name beside the weekday.
    final match = RegExp(r'^(.*?)\s*\((.+)\)\s*$').firstMatch(name);
    final weekday = weekdayNameOf(date);
    return _Upcoming(
      date: date,
      title: match == null ? name : match.group(1)!,
      subtitle: match == null ? weekday : '${match.group(2)} · $weekday',
      isFast: false,
    );
  }

  _Upcoming _fastStart(DateTime date, String fastName) {
    var end = date;
    for (var i = 1; i < 120; i++) {
      final next = DateTime(date.year, date.month, date.day + i);
      if (layState(next).fastName != fastName) break;
      end = next;
    }
    final until =
        fastName.startsWith('Божиќен') && end.month == 1 && end.day == 6
            ? 'Бадник, ${dayAndMonth(end)}'
            : dayAndMonth(end);
    return _Upcoming(
      date: date,
      title: longFastStartTitle(fastName),
      subtitle: '${weekdayNameOf(date)} · трае до $until',
      isFast: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final today = _today;
    final firstDay = _month;
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final upcomingStart = firstDay.isAfter(tomorrow) ? firstDay : tomorrow;
    final upcoming = _upcomingFrom(upcomingStart);

    return DaySwipe(
      onPrev: () => _shift(-1),
      onNext: () => _shift(1),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          kPageMargin,
          top + AppSpace.s,
          kPageMargin,
          AppSpace.xxl,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: WordFitText(
                    monthAndYear(_month.year, _month.month),
                    style: headingTextStyle(30, height: 1.1, color: c.ink),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s),
              Opacity(
                opacity: _canGoBack ? 1 : 0.4,
                child: CircleIconButton(
                  icon: Icons.chevron_left,
                  label: 'Претходен месец',
                  size: 44,
                  iconSize: 20,
                  onTap: _canGoBack ? () => _shift(-1) : null,
                ),
              ),
              const SizedBox(width: 4),
              Opacity(
                opacity: _canGoForward ? 1 : 0.4,
                child: CircleIconButton(
                  icon: Icons.chevron_right,
                  label: 'Следен месец',
                  size: 44,
                  iconSize: 20,
                  onTap: _canGoForward ? () => _shift(1) : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ListenableBuilder(
            listenable: widget.viewModel,
            builder:
                (context, _) => _MonthCard(
                  data: _dataFor(_month),
                  today: today,
                  selected: widget.viewModel.selectedDate,
                  onDay: (date) => _open(context, date),
                ),
          ),
          if (upcoming.isNotEmpty) ...[
            const SizedBox(height: 18),
            const SectionLabel('НАСКОРО'),
            const SizedBox(height: 10),
            for (final (i, item) in upcoming.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpace.s),
              _UpcomingCard(item: item, onTap: () => _open(context, item.date)),
            ],
          ],
        ],
      ),
    );
  }
}

/// The white card: weekday initials, the days, and the legend.
class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.data,
    required this.today,
    required this.selected,
    required this.onDay,
  });

  final _MonthData data;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.bigCard),
        border: Border.all(color: c.line),
      ),
      // The numbers sit in 34 px circles; they grow a little with the text
      // size, but not past what a column of a seventh of the screen holds.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: Row(
                children: [
                  for (final initial in weekdayInitials)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          initial,
                          textAlign: TextAlign.center,
                          style: uiTextStyle(
                            AppType.caption,
                            weight: 600,
                            color: c.muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            for (var row = 0; row < data.rows; row++)
              Padding(
                padding: EdgeInsets.only(top: row == 0 ? 0 : 2),
                child: Row(
                  children: [
                    for (var col = 0; col < 7; col++)
                      Expanded(child: _cell(row * 7 + col - data.offset)),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            _Legend(
              data: data,
              ranks: {
                for (var i = 0; i < data.dayCount; i++)
                  if (_rankOf(i) case final rank?) rank,
              },
            ),
          ],
        ),
      ),
    );
  }

  /// The sign the grid draws for day [index]: the great feasts only.
  TypikonRank? _rankOf(int index) => TypikonRank.ofDate(
    DateTime(data.month.year, data.month.month, index + 1),
  );

  Widget _cell(int index) {
    if (index < 0 || index >= data.dayCount) return const SizedBox(height: 48);
    final date = DateTime(data.month.year, data.month.month, index + 1);
    return _DayCell(
      date: date,
      state: data.states[index],
      rank: _rankOf(index),
      isToday: sameDay(date, today),
      isSelected: sameDay(date, selected),
      onTap: () => onDay(date),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.state,
    required this.rank,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime date;
  final DailyCalendarState state;
  final TypikonRank? rank;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final feast = state.feastName != null;
    final Color fg = isToday ? c.onPrimary : (feast ? c.primaryText : c.ink);
    final said = dayLabel(date, state, rank: rank);
    final label = isToday ? '$said, денес' : said;
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        scale: 0.92,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday ? c.primary : Colors.transparent,
                  border:
                      isSelected && !isToday
                          ? Border.all(color: c.primary, width: 2)
                          : null,
                ),
                child: Text(
                  '${date.day}',
                  style: uiTextStyle(
                    AppType.body,
                    weight: isToday || feast ? 700 : 500,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              // The same height with or without a sign, so numbers line up.
              SizedBox(height: 10, child: Center(child: _marks())),
            ],
          ),
        ),
      ),
    );
  }

  /// Under the number: the great feast's cross in a circle, or a small cross
  /// on any other feast, beside the fast's mark, so that the row stays as
  /// high as without them.
  Widget _marks() {
    final mark = FastMark(type: state.fastType, size: 6);
    final sign = rank;
    final Widget? feastMark =
        sign != null
            ? TypikonSign(rank: sign, size: 10, excludeSemantics: true)
            : state.feastName != null
            ? const FeastCross(size: 9)
            : null;
    if (feastMark == null) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        feastMark,
        if (state.fastType != FastType.noFast) ...[
          const SizedBox(width: 3),
          mark,
        ],
      ],
    );
  }
}

/// The mark under a day: a dot or a ring, dark or red, so that the four kinds
/// of fast differ by shape and fill as well as colour. No mark on a day
/// without a fast.
class FastMark extends StatelessWidget {
  const FastMark({super.key, required this.type, this.size = 6});

  final FastType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color color, bool filled) = switch (type) {
      FastType.strictFast => (c.ink, true),
      FastType.oilFast => (c.ink, false),
      FastType.fishFast => (c.primary, true),
      FastType.dairyFast => (c.primary, false),
      FastType.noFast => (Colors.transparent, true),
    };
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? color : null,
          border: filled ? null : Border.all(color: color, width: 1.5),
        ),
      ),
    );
  }
}

/// Which marks the month uses: the fasts, the feast's small cross and the
/// great feast's cross in a circle.
class _Legend extends StatelessWidget {
  const _Legend({required this.data, required this.ranks});

  final _MonthData data;

  /// The typikon signs the month's grid draws.
  final Set<TypikonRank> ranks;

  static const _names = {
    FastType.strictFast: 'Строг пост',
    FastType.oilFast: 'Пост со масло',
    FastType.fishFast: 'Пост со риба',
    FastType.dairyFast: 'Бел пост',
  };

  static const _rankNames = {TypikonRank.greatFeast: 'Голем празник'};

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = uiTextStyle(AppType.caption, color: c.inkSecondary);
    final items = <Widget>[
      for (final type in _names.keys)
        if (data.fasts.contains(type))
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FastMark(type: type, size: 8),
              const SizedBox(width: 6),
              Text(_names[type]!, style: style),
            ],
          ),
      if (data.hasFeast)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FeastCross(size: 11),
            const SizedBox(width: 6),
            Text('Празник', style: style),
          ],
        ),
      for (final rank in TypikonRank.values)
        if (ranks.contains(rank))
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TypikonSign(rank: rank, size: 12, excludeSemantics: true),
              const SizedBox(width: 6),
              Text(_rankNames[rank]!, style: style),
            ],
          ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.softLine)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 6,
        children: items,
      ),
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.item, required this.onTap});

  final _Upcoming item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = item.isFast ? c.chip : c.primaryTint;
    final onTint = item.isFast ? c.ink : c.primaryText;
    return RowCard(
      onTap: onTap,
      radius: 20,
      minHeight: 64,
      showChevron: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      semanticLabel:
          '${item.title}. ${dayAndMonth(item.date)}, ${item.subtitle}',
      leading: ExcludeSemantics(
        child: Container(
          constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${item.date.day}',
                  style: uiTextStyle(17, weight: 700, color: onTint, height: 1),
                ),
                Text(
                  monthAbbreviationOf(item.date.month),
                  style: uiTextStyle(10, weight: 600, color: onTint),
                ),
              ],
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title,
            style: uiTextStyle(
              AppType.body,
              weight: 600,
              color: c.ink,
              height: 1.3,
            ),
          ),
          Text(
            item.subtitle,
            style: uiTextStyle(AppType.small, color: c.muted),
          ),
        ],
      ),
    );
  }
}
