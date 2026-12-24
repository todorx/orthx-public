import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/theme/title_hero.dart';

const _rowStyle = TextStyle(fontFamily: 'Manrope', fontSize: 16);
const _pageStyle = TextStyle(fontFamily: 'Lora', fontSize: 30);

Widget _app() => MaterialApp(
  home: Builder(
    builder:
        (context) => Scaffold(
          body: GestureDetector(
            onTap:
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder:
                        (_) => const Scaffold(
                          body: TitleHero(
                            tag: 't',
                            text: 'Оче наш',
                            style: _pageStyle,
                          ),
                        ),
                  ),
                ),
            child: const TitleHero(tag: 't', text: 'Оче наш', style: _rowStyle),
          ),
        ),
  ),
);

/// The opacity of the flying copy of the title set in [family].
double _flightOpacity(WidgetTester tester, String family) {
  final text = find.byWidgetPredicate(
    (w) => w is Text && w.style?.fontFamily == family,
  );
  final opacity = find.ancestor(of: text, matching: find.byType(Opacity));
  return tester.widget<Opacity>(opacity.first).opacity;
}

void main() {
  testWidgets('two families cross-fade, the row fading out on the way in', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.text('Оче наш'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final early = _flightOpacity(tester, 'Lora');
    expect(early, lessThan(0.5));
    expect(_flightOpacity(tester, 'Manrope'), closeTo(1 - early, 1e-9));
    await tester.pumpAndSettle();
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('on the way back the page title starts whole, not the row one', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.text('Оче наш'));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(_flightOpacity(tester, 'Lora'), greaterThan(0.5));
    await tester.pumpAndSettle();
    expect(find.byType(Opacity), findsNothing);
  });
}
