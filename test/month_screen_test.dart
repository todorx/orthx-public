import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/models/calendar.dart';
import 'package:pravoslaven/models/orthocal.dart';
import 'package:pravoslaven/screens/month_screen.dart';
import 'package:pravoslaven/shell_scope.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/typikon_sign.dart';
import 'package:pravoslaven/viewmodels/pravoslaven_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Waits, in real time, until the view model has no day loading. A fixed
/// pause is not enough on a loaded machine, where the asset and preference
/// reads behind the first load can take longer than any guess.
Future<void> _settled(PravoslavenViewModel vm) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (vm.orthocalState.kind == OrthocalUiStateKind.loading) {
    if (DateTime.now().isAfter(deadline)) fail('the view model never settled');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<(PravoslavenViewModel, List<int>)> _pump(
  WidgetTester tester, {
  DateTime? selected,
  DayLoader? loadDay,
}) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late PravoslavenViewModel vm;
  _ignoreMissingDatabase();
  await tester.runAsync(() async {
    vm = PravoslavenViewModel(loadDay: loadDay ?? (y, m, d) async => null);
    await _settled(vm);
    vm.selectDate(selected ?? DateTime(2026, 11, 11));
    await _settled(vm);
  });
  final openedToday = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(darkTheme: false),
      home: ShellScope(
        isDark: ValueNotifier<bool>(false),
        onToggleDark: (_) {},
        onOpenDiscover: () {},
        onOpenToday: () => openedToday.add(1),
        child: Scaffold(
          body: MonthScreen(viewModel: vm, now: DateTime(2026, 11, 11)),
        ),
      ),
    ),
  );
  await tester.pump();
  // The monastic month loads from the view model; let it arrive.
  await tester.pump();
  return (vm, openedToday);
}

Finder _cell(String startsWith) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(startsWith)}'));

int _marks(FastType type) =>
    find
        .byWidgetPredicate(
          (w) => w is FastMark && w.type == type && w.size == 6,
        )
        .evaluate()
        .length;

/// The view model reads the favourites from sqflite, which a widget test does
/// not have; it reports that and carries on, so the report is let through.
void _ignoreMissingDatabase() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exception.toString().contains('databaseFactory')) return;
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('mk'));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  monasticTests();

  testWidgets('the month grid says how each day is fasted', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(find.text('Ноември 2026'), findsOneWidget);
    // Today, a Wednesday of the fish fast.
    expect(_cell('11 ноември, среда, пост со риба'), findsOneWidget);
    // The Nativity fast begins on the 28th.
    expect(_cell('28 ноември, сабота'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^28 ноември.*Божиќен Пост')),
      findsOneWidget,
    );
    // A day with no fast says nothing of one.
    expect(find.bySemanticsLabel('12 ноември, четврток'), findsOneWidget);
    // Marks differ by shape and fill: Wednesdays and Fridays and the first
    // two days of the Nativity fast are fish, 30 November is oil.
    expect(_marks(FastType.fishFast), 10);
    expect(_marks(FastType.oilFast), 1);
    expect(_marks(FastType.strictFast), 0);
    semantics.dispose();
  });

  testWidgets('feasts are marked and the legend lists what occurs', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(
      find.bySemanticsLabel(RegExp('^8 ноември.*празник')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^21 ноември.*празник.*Аранѓеловден')),
      findsOneWidget,
    );
    expect(find.text('Празник'), findsOneWidget);
    expect(find.text('Пост со риба'), findsOneWidget);
    expect(find.text('Пост со масло'), findsOneWidget);
    expect(find.text('Строг пост'), findsNothing);
    expect(find.text('Бел пост'), findsNothing);
    semantics.dispose();
  });

  testWidgets('only a great feast gets a sign under the number', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    // December 2026: Воведение on the 4th is the month's one great feast;
    // Свети Климент on the 8th and Свети Никола on the 19th are not. The
    // lectionary's own ranks, here a feast of the Lord on every day, are not
    // used.
    await _pump(
      tester,
      selected: DateTime(2026, 12, 2),
      loadDay:
          (y, m, d) async =>
              OrthocalDay(year: y, month: m, day: d, weekday: 1, feastLevel: 8),
    );
    await tester.pump();
    final grid = tester
        .widgetList<TypikonSign>(find.byType(TypikonSign))
        .where((s) => s.size == 10);
    expect(grid.map((s) => s.rank), [TypikonRank.greatFeast]);
    expect(
      find.bySemanticsLabel(RegExp('^4 декември.*голем празник')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^8 декември.*голем празник')),
      findsNothing,
    );
    expect(find.text('Голем празник'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a month with no great feast has no signs and no legend row', (
    tester,
  ) async {
    // November 2026: Аранѓеловден and the Apostle Matthew, neither a great
    // feast.
    await _pump(tester);
    await tester.pump();
    expect(find.byType(TypikonSign), findsNothing);
    expect(find.text('Голем празник'), findsNothing);
  });

  testWidgets('a feast day has a small cross, and the legend explains it', (
    tester,
  ) async {
    // November 2026: Митровден (8) and Аранѓеловден (21) are feasts.
    await _pump(tester);
    await tester.pump();
    final crosses = tester.widgetList<FeastCross>(find.byType(FeastCross));
    final inGrid = crosses.where((c) => c.size == 9).length;
    expect(inGrid, greaterThanOrEqualTo(2));
    // One in the legend, beside „Празник“, instead of a red „8“.
    expect(crosses.where((c) => c.size == 11), hasLength(1));
    expect(find.text('Празник'), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(of: find.text('Празник'), matching: find.byType(Row)),
        matching: find.byType(FeastCross),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a great feast has its cross in a circle, not the small cross', (
    tester,
  ) async {
    // December 2026: Воведение on the 4th.
    await _pump(tester, selected: DateTime(2026, 12, 2));
    await tester.pump();
    final grid = tester
        .widgetList<TypikonSign>(find.byType(TypikonSign))
        .where((s) => s.size == 10);
    expect(grid, hasLength(1));
    // The other feasts of December (Климент, Никола) have the small cross.
    expect(
      tester
          .widgetList<FeastCross>(find.byType(FeastCross))
          .where((c) => c.size == 9),
      isNotEmpty,
    );
  });

  testWidgets('tapping a day selects it and opens the Денес tab', (
    tester,
  ) async {
    final (vm, openedToday) = await _pump(tester);
    await tester.tap(find.text('17'));
    await tester.pump();
    expect(vm.selectedDate, DateTime(2026, 11, 17));
    expect(openedToday, hasLength(1));
    await tester.runAsync(() => _settled(vm));
  });

  testWidgets('НАСКОРО lists 21 November first, then the fast, then feasts', (
    tester,
  ) async {
    final (vm, openedToday) = await _pump(tester);
    expect(find.text('НАСКОРО'), findsOneWidget);
    final first = find.text('Собор на Свети Архангел Михаил');
    final fast = find.text('Почеток на Божиќниот пост');
    final entrance = find.text('Воведение на Пресвета Богородица');
    expect(first, findsOneWidget);
    expect(find.text('Аранѓеловден · сабота'), findsOneWidget);
    expect(fast, findsOneWidget);
    expect(find.text('сабота · трае до Бадник, 6 јануари'), findsOneWidget);
    expect(entrance, findsOneWidget);
    expect(tester.getTopLeft(first).dy, lessThan(tester.getTopLeft(fast).dy));
    expect(
      tester.getTopLeft(fast).dy,
      lessThan(tester.getTopLeft(entrance).dy),
    );
    // Four feasts and the fast: the fifth card is not there.
    await tester.tap(first);
    await tester.pump();
    expect(vm.selectedDate, DateTime(2026, 11, 21));
    expect(openedToday, hasLength(1));
    await tester.runAsync(() => _settled(vm));
  });

  testWidgets('the buttons and a swipe change the month, within 1901-2099', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.bySemanticsLabel('Следен месец'));
    await tester.pump();
    expect(find.text('Декември 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Претходен месец'));
    await tester.pump();
    await tester.fling(find.text('НАСКОРО'), const Offset(300, 0), 1000);
    await tester.pump();
    expect(find.text('Октомври 2026'), findsOneWidget);
  });

  testWidgets('January 1901 has no earlier month', (tester) async {
    final (vm, _) = await _pump(tester, selected: DateTime(1901, 1, 10));
    expect(find.text('Јануари 1901'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Претходен месец'));
    await tester.pump();
    expect(find.text('Јануари 1901'), findsOneWidget);
    await tester.runAsync(() => _settled(vm));
  });
}

void monasticTests() {
  testWidgets('with the monastic setting on, the grid shows the Typikon fast', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'monastic_fasting': true});
    final semantics = tester.ensureSemantics();
    // Wednesday 11 November is fish in the world; here the lectionary says
    // dry eating that day, and no fast on the rest.
    final (vm, _) = await _pump(
      tester,
      loadDay:
          (y, m, d) async => OrthocalDay(
            year: y,
            month: m,
            day: d,
            weekday: DateTime(y, m, d).weekday,
            fastLevel: d == 11 ? 1 : 0,
            fastException: 0,
          ),
    );
    expect(vm.monasticFasting, isTrue);
    await tester.pumpMonastic();
    expect(_cell('11 ноември, среда, строг пост'), findsOneWidget);
    expect(_marks(FastType.strictFast), 1);
    expect(_marks(FastType.fishFast), 0);
    expect(_marks(FastType.oilFast), 0);
    expect(find.text('Строг пост'), findsOneWidget);
    expect(find.text('Пост со риба'), findsNothing);
    semantics.dispose();
  });
}

extension on WidgetTester {
  Future<void> pumpMonastic() async {
    await pump();
    await pump();
  }
}
