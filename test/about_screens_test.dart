import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/app_version.dart';
import 'package:pravoslaven/screens/bible_notice.dart';
import 'package:pravoslaven/screens/credits_screen.dart';
import 'package:pravoslaven/screens/discover_screen.dart';
import 'package:pravoslaven/screens/legal_screen.dart';
import 'package:pravoslaven/services/app_preferences.dart';
import 'package:pravoslaven/theme/app_theme.dart';

Widget _discover({bool dark = false}) => MaterialApp(
  theme: buildAppTheme(darkTheme: dark),
  home: DiscoverScreen(
    onOpenSaints: () {},
    onOpenHolySites: () {},
    notificationSettings: const DailyNotificationSettings(),
    onToggleNotification: (_) {},
    onPickNotificationTime: () {},
    monasticFasting: false,
    onMonasticFasting: (_) {},
    showAdditionalReadings: false,
    onShowAdditionalReadings: (_) {},
  ),
);

Future<void> _tapRow(WidgetTester tester, String title) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pump();
  await tester.scrollUntilVisible(
    find.text(title),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
  // Assets load on the real clock, not the test's.
  for (
    var i = 0;
    i < 40 &&
        find.byType(LegalDocumentScreen).evaluate().isNotEmpty &&
        find.byType(Markdown).evaluate().isEmpty;
    i++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the About rows are on Откриј, with the version', (tester) async {
    await tester.pumpWidget(_discover());
    for (final t in [
      'Политика за приватност',
      'Услови за користење',
      'Заслуги',
      'Лиценци за софтвер',
      'Верзија',
    ]) {
      await tester.scrollUntilVisible(
        find.text(t),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text(kAppVersion), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('the privacy policy opens and shows its heading and table '
        '(${dark ? 'dark' : 'light'})', (tester) async {
      await tester.pumpWidget(_discover(dark: dark));
      await _tapRow(tester, 'Политика за приватност');
      expect(find.byType(LegalDocumentScreen), findsOneWidget);
      expect(
        find.textContaining(
          'Политика за приватност — Кандило',
          findRichText: true,
        ),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.textContaining('Кои податоци се чуваат', findRichText: true),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.scrollUntilVisible(
        find.byType(Table),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(Table), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the terms open', (tester) async {
    await tester.pumpWidget(_discover());
    await _tapRow(tester, 'Услови за користење');
    expect(find.byType(LegalDocumentScreen), findsOneWidget);
    expect(find.textContaining('Услови'), findsWidgets);
  });

  testWidgets('the credits open and carry the required credits', (
    tester,
  ) async {
    await tester.pumpWidget(_discover());
    await _tapRow(tester, 'Заслуги');
    expect(find.byType(CreditsScreen), findsOneWidget);
    // Tall enough that the lazy list builds every card at once.
    tester.view.physicalSize = const Size(800, 8000);
    await tester.pumpAndSettle();
    final all = StringBuffer();
    for (final w in tester.widgetList<Text>(
      find.byType(Text, skipOffstage: false),
    )) {
      all.writeln(w.data ?? w.textSpan?.toPlainText() ?? '');
    }
    final text = all.toString();
    for (final needle in [
      'Охридска Архиепископија',
      'OrthoCal',
      kBibleCopyrightNotice,
      'OpenFreeMap',
      'OpenMapTiles',
      'OpenStreetMap',
      'Manrope',
      'Lora',
      'RHVoice',
      '© UNICEF',
      'NonCommercial-NoDerivatives 4.0',
      'GNU General Public License',
    ]) {
      expect(text, contains(needle));
    }
  });

  testWidgets('the software licences page opens', (tester) async {
    await tester.pumpWidget(_discover());
    await _tapRow(tester, 'Лиценци за софтвер');
    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.textContaining(kAppVersion), findsWidgets);
  });

  test('the legal documents are bundled from docs/ itself', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final a in [
      kPrivacyPolicyAsset,
      kTermsOfServiceAsset,
      kIconCreditsAsset,
    ]) {
      expect(File(a).existsSync(), isTrue, reason: a);
      expect(pubspec, contains('- $a'), reason: a);
    }
  });

  testWidgets(
    'Светињи church illustration stays clear of the title on phone width',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_discover());
      await tester.pumpAndSettle();

      final church = find.byWidgetPredicate((w) {
        if (w is! Image) return false;
        final provider =
            w.image is ResizeImage
                ? (w.image as ResizeImage).imageProvider
                : w.image;
        return provider is AssetImage &&
            provider.assetName == 'assets/images/holy-sites-church.png';
      });
      expect(church, findsOneWidget);

      final churchRect = tester.getRect(church);
      final titleRect = tester.getRect(find.text('Светињи'));
      expect(
        churchRect.overlaps(titleRect),
        isFalse,
        reason: 'Church art $churchRect overlaps Светињи title $titleRect',
      );
    },
  );
}
