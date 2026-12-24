import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/skeleton.dart';

Widget _host({bool disableAnimations = false}) => MaterialApp(
  theme: buildAppTheme(darkTheme: false),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: const Scaffold(
      body: SkeletonList(semanticLabel: 'Се вчитуваат читањата…'),
    ),
  ),
);

Finder get _fade => find.descendant(
  of: find.byType(SkeletonPulse),
  matching: find.byType(FadeTransition),
);

void main() {
  testWidgets('shows skeleton cards with the loading text as its label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host());
    expect(find.byType(SkeletonCard), findsNWidgets(3));
    expect(find.bySemanticsLabel('Се вчитуваат читањата…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    handle.dispose();
  });

  testWidgets('pulses, and keeps still with disableAnimations', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<FadeTransition>(_fade).opacity.value, lessThan(1));
  });

  testWidgets('does not pulse with disableAnimations', (tester) async {
    await tester.pumpWidget(_host(disableAnimations: true));
    await tester.pump(const Duration(milliseconds: 600));
    expect(_fade, findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
