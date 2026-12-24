import '../app_features.dart';
import 'package:flutter/material.dart';

import '../data/mk_feast_names.dart';
import '../data/orthodox_calendar.dart';
import '../data/saint_icons.dart';
import '../models/calendar.dart';
import '../services/read_aloud.dart';
import '../theme/app_theme.dart';
import '../theme/entrances.dart';
import '../theme/read_aloud_controls.dart';
import '../theme/typikon_sign.dart';
import '../viewmodels/pravoslaven_viewmodel.dart';
import 'calendar/date_headline.dart';
import 'calendar/day_card.dart';
import 'calendar/day_text.dart';
import 'calendar/fasting.dart';
import 'calendar/hymns.dart';
import 'calendar/readings.dart';
import 'calendar/saint_dialog.dart';
import 'calendar/saints_section.dart';
import 'calendar/spoken_day.dart';

export 'calendar/readings.dart'
    show liturgyReadings, localizeReadingSource, noApostleAndGospelText;

/// The Денес tab: one day. The selected day (today at first) is set large
/// over a strip of its week, a red card with the day's headline and fast, and
/// below it the readings, the hymns and the commemorations, each item a card.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.viewModel,
    this.showAdditionalReadings = false,
    this.onNavigateToBible,
    this.onNavigateToSaint,
    this.now,
  });

  final PravoslavenViewModel viewModel;
  final bool showAdditionalReadings;
  final void Function(String display)? onNavigateToBible;
  final void Function(String saintId)? onNavigateToSaint;

  /// The current time, for tests; the clock otherwise.
  final DateTime? now;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  /// What the day reads aloud as.
  static const String _readingOwner = 'today';

  late DateTime _readDate;

  @override
  void initState() {
    super.initState();
    _readDate = widget.viewModel.selectedDate;
    widget.viewModel.addListener(_onViewModelChanged);
  }

  @override
  void didUpdateWidget(CalendarScreen old) {
    super.didUpdateWidget(old);
    if (old.viewModel != widget.viewModel) {
      old.viewModel.removeListener(_onViewModelChanged);
      widget.viewModel.addListener(_onViewModelChanged);
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    ReadAloud.instance.stopFor(_readingOwner);
    super.dispose();
  }

  /// A reading of one day ends when another is chosen.
  void _onViewModelChanged() {
    final selected = widget.viewModel.selectedDate;
    if (!sameDay(selected, _readDate)) {
      _readDate = selected;
      ReadAloud.instance.stopFor(_readingOwner);
    }
  }

  /// The selected day, read aloud: see [spokenDay].
  void _listen() {
    final vm = widget.viewModel;
    final state = vm.calendarState;
    final shown = shownReadings(
      vm.orthocalState.day,
      showAdditional: widget.showAdditionalReadings,
    );
    final headings = _headings();
    ReadAloud.instance.speak(
      _readingOwner,
      spokenDay(
        date: vm.selectedDate,
        today: widget.now ?? DateTime.now(),
        oldStyleDate: _oldStyleDate(state),
        headings:
            headings.isNotEmpty
                ? headings
                : [
                  if (vm.commemorations.isNotEmpty)
                    vm.commemorations.first.name,
                ],
        chips: _chips(),
        fastType: state.fastType,
        fastName: state.fastName,
        noReadingsText:
            vm.orthocalState.kind == OrthocalUiStateKind.success &&
                    shown.noLiturgy
                ? noApostleAndGospelText
                : null,
        readings: [
          for (final r in shown.readings)
            (label: readingLabelOf(r), display: r.display),
        ],
        hymns: vm.hymns,
      ),
    );
  }

  /// "29 октомври по стар стил" from the engine's "29 октомври (Стар стил)".
  String _oldStyleDate(DailyCalendarState state) {
    final church =
        state.churchDate
            .replaceAll(
              RegExp(r'\s*\(\s*Стар\s+стил\s*\)', caseSensitive: false),
              '',
            )
            .trim();
    return church.isEmpty ? '' : '$church по стар стил';
  }

  /// "Глас 6", then "Недела 19 по Педесетница" or on a weekday "19. седмица
  /// по Педесетница". The tone alone outside the Pentecost season, nothing in
  /// Holy Week.
  List<String> _chips() {
    final day = widget.viewModel.orthocalState.day;
    if (day == null) return const [];
    final week = day.pentecostWeek;
    final tone = day.tone ?? 0;
    return [
      if (tone > 0) 'Глас $tone',
      if (week != null)
        day.weekday == 0
            ? 'Недела $week по Педесетница'
            : '$week. седмица по Педесетница',
    ];
  }

  /// The day's feasts. The lectionary's list used to be dropped in
  /// `toOrthocalDay`, which is why days like 9 August lost Panteleimon and
  /// 19 January showed nothing at all.
  List<String> _headings() => MkFeastNames.dayLines(
    widget.viewModel.calendarState.feastName,
    widget.viewModel.orthocalState.day?.feasts,
  );

  void _showFastDetails() {
    final state = widget.viewModel.calendarState;
    showFastSheet(
      context,
      fastType: state.fastType,
      fastName: state.fastName,
      faithfulRule: !widget.viewModel.monasticFasting,
    );
  }

  /// The saint's page: on the saints tab when the shell gives a way there, in
  /// a sheet otherwise.
  void _openSaint(String saintId) {
    if (widget.onNavigateToSaint != null) {
      widget.onNavigateToSaint!(saintId);
    } else {
      _showSaintDetails(saintId);
    }
  }

  void _showSaintDetails(String saintId) =>
      showSaintDialog(context, viewModel: widget.viewModel, saintId: saintId);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final calendarState = vm.calendarState;
        final orthocalState = vm.orthocalState;
        final top = MediaQuery.paddingOf(context).top;
        final today = widget.now ?? DateTime.now();
        void previousDay() =>
            vm.selectDate(OrthodoxCalendar.addDays(vm.selectedDate, -1));
        void nextDay() =>
            vm.selectDate(OrthodoxCalendar.addDays(vm.selectedDate, 1));

        final headings = _headings();
        final headline =
            headings.isNotEmpty
                ? headings.first
                : (vm.commemorations.isEmpty
                    ? null
                    : vm.commemorations.first.name);
        // The icon of the day's headline, and the saint's page it opens when
        // the headline is one of the day's commemorations.
        final iconAsset = SaintIcons.assetFor(headline);
        final iconSaint =
            headline == null
                ? null
                : vm.commemorations
                    .where((s) => MkFeastNames.restates(headline, s.name))
                    .firstOrNull;

        return Column(
          children: [
            Expanded(
              child: DaySwipe(
                onPrev: previousDay,
                onNext: nextDay,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    kPageMargin,
                    top + AppSpace.s,
                    kPageMargin,
                    AppSpace.xxl,
                  ),
                  children: [
                    DayHeader(
                      date: vm.selectedDate,
                      today: today,
                      onPickDate: () => _pickDate(vm),
                      onToday: vm.selectToday,
                      listenOwner: _readingOwner,
                      onListen: _listen,
                    ),
                    const SizedBox(height: 22),
                    WeekStrip(
                      selected: vm.selectedDate,
                      // The selected day follows the monastic setting; the others
                      // of the week are shown by the rule kept in the world.
                      stateFor:
                          (date) =>
                              sameDay(date, vm.selectedDate)
                                  ? calendarState
                                  : layState(date),
                      onSelect: vm.selectDate,
                    ),
                    const SizedBox(height: 22),
                    RiseIn(
                      child: DayCard(
                        oldStyleDate: _oldStyleDate(calendarState),
                        headline: headline,
                        moreLines: headings.skip(1).toList(),
                        chips: _chips(),
                        fastType: calendarState.fastType,
                        onFastTap: _showFastDetails,
                        rank: TypikonRank.ofDate(vm.selectedDate),
                        iconAsset: iconAsset,
                        onIconTap:
                            iconSaint == null || !kSaintPagesVisible
                                ? null
                                : () => _openSaint(iconSaint.id),
                      ),
                    ),
                    const SizedBox(height: 22),
                    ReadingsSection(
                      orthocalState: orthocalState,
                      selectedDate: vm.selectedDate,
                      showAdditionalReadings: widget.showAdditionalReadings,
                      viewModel: vm,
                      onRetry: () => vm.loadOrthocalData(vm.selectedDate),
                      onNavigateToBible: widget.onNavigateToBible,
                    ),
                    if (vm.hymns.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      HymnsSection(hymns: vm.hymns),
                    ],
                    const SizedBox(height: 22),
                    SaintsOfTheDaySection(
                      orthocalState: orthocalState,
                      viewModel: vm,
                      onSaintTap: kSaintPagesVisible ? _openSaint : null,
                    ),
                  ],
                ),
              ),
            ),
            const ReadAloudBar(owner: _readingOwner),
          ],
        );
      },
    );
  }

  /// Jumps straight to a day, rather than a day at a time to Christmas.
  Future<void> _pickDate(PravoslavenViewModel vm) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: vm.selectedDate,
      // The Julian offset of 13 days holds from 1900 to 2099.
      firstDate: DateTime(1901),
      lastDate: DateTime(2099, 12, 31),
      helpText: 'Изберете датум',
    );
    if (picked != null) vm.selectDate(picked);
  }
}
