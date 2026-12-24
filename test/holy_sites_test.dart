import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/data/holy_sites_data.dart';
import 'package:pravoslaven/data/holy_sites_more.dart';
import 'package:pravoslaven/data/macedonia_outline.dart';
import 'package:pravoslaven/screens/calendar/row_card.dart';
import 'package:pravoslaven/screens/holy_sites_screen.dart';
import 'package:pravoslaven/theme/app_widgets.dart';
import 'package:pravoslaven/theme/app_theme.dart';

/// Ray casting: whether (lat, lon) falls inside [ring].
bool _inside(List<(double, double)> ring, double lat, double lon) {
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final (yi, xi) = ring[i];
    final (yj, xj) = ring[j];
    if ((yi > lat) != (yj > lat) &&
        lon < (xj - xi) * (lat - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

Future<bool> _online() async => true;
Future<bool> _offline() async => false;

Widget _app({
  Future<bool> Function() isOnline = _online,
  bool dark = false,
  double textScale = 1,
}) => MaterialApp(
  theme: buildAppTheme(darkTheme: dark),
  builder:
      (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
  home: HolySitesScreen(isOnline: isOnline),
);

void main() {
  test('every site lies inside the border', () {
    final outside = [
      for (final s in [...holySites, ...moreHolySites])
        if (!_inside(macedoniaBorder, s.lat, s.lon)) '${s.name}, ${s.place}',
    ];
    expect(outside, isEmpty);
  });

  test('no Catholic church and no memorial is on the map', () {
    // Wikidata gives some Catholic churches no religion, so the generator's
    // religion filter lets them through; each of these was checked against
    // the Catholic dioceses' own lists (Roman Catholic Skopje, Greek Catholic
    // Strumica-Skopje). The last two are not churches at all.
    const notOrthodox = {
      'Црква „Св. Тереза Калкутска“, Скопје',
      'Црква „Св. Кирил и Методиј и Св. Венедикт“, Охрид',
      'Капела „Марија Назаретска“, Радово',
      'Црква „Св. Кирил и Методиј“, Богданци',
      'Црква „Св. Климент Охридски“, Стојаково',
      'Црква „Св. Петар и Павле“, Гевгелија',
      'Црква „Успение на Пресвета Богородица“, Нова Маала',
      'Црква „Св. Ѓорѓи“, Чанаклија',
      'Спомен-костурница (Удово), Валандово',
      'Ранохристијанска епископија Стенче, Брвеница',
    };
    final listed = {
      for (final s in [...holySites, ...moreHolySites]) '${s.name}, ${s.place}',
    };
    expect(listed.intersection(notOrthodox), isEmpty);
  });

  test('no site is listed twice', () {
    final keys = {for (final s in holySites) '${s.name}|${s.place}'};
    expect(keys.length, holySites.length);
  });

  testWidgets('a screen reader can open a single site', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    await tester.pump();

    tester.semantics.tap(find.semantics.byLabel('Бигорски манастир, Ростуше'));
    await tester.pumpAndSettle();

    expect(find.text('Бигорски манастир'), findsOneWidget);
    expect(find.text('Манастир · Ростуше'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a tap on the Ohrid cluster lists every site there', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    await tester.pump();

    const sophia = 'Црква „Св. Софија“';
    // A plain tap, not the screen reader's: the map gathers the neighbours.
    await tester.tap(
      find.bySemanticsLabel('$sophia, Охрид'),
      warnIfMissed: false,
    );
    // The map waits out a possible double tap before it takes a single one.
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(find.text(sophia), findsOneWidget);
    expect(find.text('Црква „Св. Јован Канео“'), findsOneWidget);
    expect(find.text('Црква „Пресвета Богородица Перивлепта“'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a tap on empty ground opens nothing', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    await tester.tapAt(
      tester.getTopLeft(find.byKey(HolySitesScreen.mapKey)) +
          const Offset(2, 2),
    );
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('the zoom buttons zoom in and back out to the whole country', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    await tester.pump();

    // Two sites near the middle, so a zoom on the middle keeps both in view.
    double spread() =>
        (tester.getCenter(
                  find.bySemanticsLabel('Ветерски манастир, Ветерско'),
                ) -
                tester.getCenter(
                  find.bySemanticsLabel('Манастир Трескавец, Прилеп'),
                ))
            .distance;
    final before = spread();

    await tester.tap(find.byTooltip('Зумирај'));
    await tester.pump();
    expect(spread(), closeTo(before * 2, 0.5));

    await tester.tap(find.byTooltip('Одзумирај'));
    await tester.tap(find.byTooltip('Зумирај'));
    await tester.tap(find.byTooltip('Цела Македонија'));
    await tester.pump();
    expect(spread(), closeTo(before, 0.5));
    semantics.dispose();
  });

  testWidgets('a search without dots or quotes finds the site and opens it', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Пребарај'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'св наум');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Манастир „Св. Наум“'));
    await tester.pumpAndSettle();

    expect(find.text('Манастир · Охрид'), findsOneWidget);
    expect(find.text('Насоки'), findsOneWidget);
  });

  testWidgets('offline, the map asks once to turn the internet on', (
    tester,
  ) async {
    await tester.pumpWidget(_app(isOnline: _offline));
    await tester.pumpAndSettle();

    expect(find.text('Нема интернет'), findsOneWidget);
    expect(find.text('Вклучи интернет'), findsOneWidget);

    await tester.tap(find.text('Продолжи без'));
    await tester.pumpAndSettle();
    // The dialog goes; the strip above the map keeps the same offer.
    expect(find.text('Нема интернет'), findsNothing);
    expect(find.text('Нема интернет: мапата е без улици.'), findsOneWidget);
  });

  testWidgets('online, the map asks nothing', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Нема интернет: мапата е без улици.'), findsNothing);
  });

  test('the village churches are there too, Negotino among them', () {
    expect(moreHolySites.length, greaterThan(2000));
    final negotino = [
      for (final s in moreHolySites)
        if (s.place == 'Неготино') s.name,
    ];
    expect(negotino, contains('Манастир „Св. Ѓорѓи“'));
    expect(negotino, contains('Црква „Св. Атанасиј Велики“'));
  });

  testWidgets('a search in Latin letters finds a village church', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Пребарај'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'negotino atanasij');
    await tester.pumpAndSettle();

    expect(find.text('Црква „Св. Атанасиј Велики“'), findsOneWidget);
  });

  testWidgets('the page has a top bar, a legend and the hint', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.text('Светињи'), findsOneWidget);
    expect(find.bySemanticsLabel('Назад'), findsOneWidget);
    expect(find.bySemanticsLabel('Пребарај'), findsOneWidget);
    expect(find.text('Манастир'), findsOneWidget);
    expect(find.text('Црква'), findsOneWidget);
    expect(find.textContaining('Допрете знак'), findsOneWidget);
    // The map is in a rounded frame, and online there is no offline card.
    expect(find.byKey(HolySitesScreen.mapKey), findsOneWidget);
    expect(find.byType(AppCard), findsNothing);
    semantics.dispose();
  });

  testWidgets('offline, a quiet card offers the internet settings', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(isOnline: _offline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Продолжи без'));
    await tester.pumpAndSettle();

    expect(find.byType(AppCard), findsOneWidget);
    expect(find.text('Нема интернет: мапата е без улици.'), findsOneWidget);
    expect(find.bySemanticsLabel('Вклучи'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a site opens as a card with both ways there', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    await tester.pump();

    tester.semantics.tap(find.semantics.byLabel('Бигорски манастир, Ростуше'));
    await tester.pumpAndSettle();

    expect(find.byType(AppCard), findsOneWidget);
    expect(find.text('Насоки'), findsOneWidget);
    expect(find.text('Отвори во Мапи'), findsOneWidget);
    expect(find.bySemanticsLabel('Насоки'), findsOneWidget);
    expect(find.bySemanticsLabel('Отвори во Мапи'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the search lists the sites as separate cards', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Пребарај'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ohrid sofija');
    await tester.pumpAndSettle();
    expect(find.byType(RowCard), findsWidgets);
    expect(find.text('Црква „Св. Софија“'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ччччч');
    await tester.pumpAndSettle();
    expect(find.text('Нема такво место на мапата.'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('no overflow at 320 wide and 200% text, dark: ', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _app(isOnline: _offline, dark: dark, textScale: 2),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Продолжи без'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // A site sheet and the search sheet, both over the map.
      await tester.tap(find.bySemanticsLabel('Пребарај'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ohrid');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Црква „Св. Софија“'));
      await tester.pumpAndSettle();
      expect(find.text('Насоки'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('map attribution links meet the 48dp touch target height', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    await tester.pump();

    for (final label in [
      'OpenFreeMap',
      '© OpenMapTiles',
      'Data from OpenStreetMap',
    ]) {
      final size = tester.getSize(find.bySemanticsLabel(label));
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
    }
    semantics.dispose();
  });

  testWidgets('online, when map tiles fail to load, a quiet retry pill appears', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(darkTheme: false),
        home: HolySitesScreen(
          isOnline: _online,
          readStyle: (_) async {
            attempts++;
            throw Exception('tile server unreachable');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(attempts, greaterThanOrEqualTo(1));
    final before = attempts;
    expect(find.text('Мапата не се вчита'), findsOneWidget);
    expect(find.bySemanticsLabel('Обиди се повторно'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Обиди се повторно'));
    await tester.pumpAndSettle();
    expect(attempts, greaterThan(before));
  });
}
