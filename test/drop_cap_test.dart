import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/drop_cap.dart';
import 'package:pravoslaven/theme/rubric.dart';

// The test font draws every glyph as a square of its size, so line breaks fall
// at fixed, predictable places.
const TextStyle _body = TextStyle(fontSize: 10, height: 1.5);

String _words(int count) =>
    List.generate(count, (i) => 'збор${i % 10}').join(' ');

/// How many lines [text] takes at [width].
int _lines(String text, double width, {TextScaler? scaler}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: _body),
    textDirection: TextDirection.ltr,
    textScaler: scaler ?? TextScaler.noScaling,
  )..layout(maxWidth: width);
  return painter.computeLineMetrics().length;
}

void main() {
  group('splitDropCap', () {
    test('takes the first letter', () {
      final parts = splitDropCap('Оче наш');
      expect(parts.cap, 'О');
      expect(parts.rest, 'че наш');
    });

    test('keeps a quote or punctuation with the letter', () {
      final parts = splitDropCap('„Блажен си“, рече.');
      expect(parts.cap, '„Б');
      expect(parts.rest, 'лажен си“, рече.');
    });

    test('skips leading white space and takes a figure as a cap', () {
      expect(splitDropCap('\n 1. Верувам').cap, '1');
    });

    test('has no cap when there is no letter', () {
      expect(splitDropCap('— … !').cap, isNull);
      expect(splitDropCap('').cap, isNull);
    });
  });

  group('layoutDropCap', () {
    test('the lines beside the cap are three, and the rest runs below', () {
      final text = 'П${_words(60)}';
      final layout = layoutDropCap(
        text: text,
        style: _body,
        maxWidth: 300,
        scaler: TextScaler.noScaling,
      );
      expect(layout.plain, isFalse);
      expect(layout.cap, 'П');
      expect(_lines(layout.beside, 300 - layout.capWidth), 3);
      expect(layout.below, isNotEmpty);
      // Nothing is lost or repeated.
      final rest = text.substring(1);
      expect(
        '${layout.beside} ${layout.below}'.replaceAll(RegExp(r'\s+'), ' '),
        rest.replaceAll(RegExp(r'\s+'), ' '),
      );
      expect(layout.blockHeight, closeTo(3 * 15, 0.01));
    });

    test('the gap beside the cap stays tight so the first word stays whole', () {
      final layout = layoutDropCap(
        text: 'Очите ${_words(60)}',
        style: _body,
        maxWidth: 300,
        scaler: TextScaler.noScaling,
      );
      expect(layout.plain, isFalse);
      final capPainter = TextPainter(
        text: TextSpan(
          text: 'О',
          style: _body.copyWith(
            fontSize: layout.capFontSize,
            fontWeight: FontWeight.w700,
            fontStyle: FontStyle.normal,
            fontVariations: const [FontVariation('wght', 700)],
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(layout.capWidth - capPainter.width, lessThanOrEqualTo(3));
    });

    test('more lines beside the cap when asked', () {
      final layout = layoutDropCap(
        text: 'П${_words(80)}',
        style: _body,
        maxWidth: 300,
        scaler: TextScaler.noScaling,
        lines: 4,
      );
      expect(_lines(layout.beside, 300 - layout.capWidth), 4);
    });

    test('hard line breaks end the lines beside the cap', () {
      final layout = layoutDropCap(
        text:
            'Оче наш, Кој си на небесата,\nда се свети името Твое,\n'
            'да дојде царството Твое,\nда биде волјата Твоја,\nкако на небото',
        style: _body,
        maxWidth: 400,
        scaler: TextScaler.noScaling,
      );
      expect(layout.plain, isFalse);
      expect(layout.beside.split('\n'), hasLength(3));
      expect(layout.below, startsWith('да биде'));
    });

    test('a text too short for the cap is set plainly', () {
      final layout = layoutDropCap(
        text: 'Кратко.',
        style: _body,
        maxWidth: 300,
        scaler: TextScaler.noScaling,
      );
      expect(layout.plain, isTrue);
      expect(layout.cap, 'К');
      expect(layout.beside, 'ратко.');
      expect(layout.below, isEmpty);
    });

    test('a text of no letters is set plainly, whole', () {
      final layout = layoutDropCap(
        text: '— …',
        style: _body,
        maxWidth: 300,
        scaler: TextScaler.noScaling,
      );
      expect(layout.plain, isTrue);
      expect(layout.cap, isNull);
      expect(layout.beside, '— …');
    });

    test('a bigger text scale makes a bigger cap and keeps three lines', () {
      final text = 'П${_words(80)}';
      final normal = layoutDropCap(
        text: text,
        style: _body,
        maxWidth: 300,
        scaler: TextScaler.noScaling,
      );
      const big = TextScaler.linear(2);
      final scaled = layoutDropCap(
        text: text,
        style: _body,
        maxWidth: 300,
        scaler: big,
      );
      expect(scaled.capFontSize, greaterThan(normal.capFontSize));
      expect(_lines(scaled.beside, 300 - scaled.capWidth, scaler: big), 3);
    });

    group('a cap that hangs below its baseline', () {
      // Where the cap's lowest ink falls, from the top of the block, and where
      // the first full-width line starts.
      ({double bottom, double next}) reach(String text) {
        final layout = layoutDropCap(
          text: text,
          style: _body,
          maxWidth: 300,
          scaler: TextScaler.noScaling,
        );
        expect(layout.plain, isFalse);
        final probe = TextPainter(
          text: const TextSpan(text: 'Ag', style: _body),
          textDirection: TextDirection.ltr,
        )..layout();
        final lineHeight = probe.height;
        final baseline = probe.computeDistanceToActualBaseline(
          TextBaseline.alphabetic,
        );
        final bottom =
            2 * lineHeight +
            baseline +
            capDescentEm(layout.cap!) * layout.capFontSize;
        return (bottom: bottom, next: layout.blockHeight);
      }

      for (final letter in ['Д', 'Ц', 'Щ', 'Џ']) {
        test('$letter does not reach the first full-width line', () {
          final r = reach('$letter${_words(80)}');
          expect(r.bottom, lessThanOrEqualTo(r.next + 0.01));
        });

        test('$letter has a fourth line beside it', () {
          final layout = layoutDropCap(
            text: '$letter${_words(80)}',
            style: _body,
            maxWidth: 300,
            scaler: TextScaler.noScaling,
          );
          expect(layout.besideLines, 4);
          expect(_lines(layout.beside, 300 - layout.capWidth), 4);
          expect(layout.blockHeight, closeTo(4 * 15, 0.01));
        });
      }

      test('О and С keep the three lines they had', () {
        for (final letter in ['О', 'С']) {
          final layout = layoutDropCap(
            text: '$letter${_words(80)}',
            style: _body,
            maxWidth: 300,
            scaler: TextScaler.noScaling,
          );
          expect(layout.besideLines, 3);
          expect(_lines(layout.beside, 300 - layout.capWidth), 3);
          expect(layout.blockHeight, closeTo(3 * 15, 0.01));
        }
      });
    });
  });

  group('splitAmen', () {
    test('sets the closing Амин. apart', () {
      final parts = splitAmen('Зашто Твое е царството. Амин.');
      expect(parts.body, 'Зашто Твое е царството.');
      expect(parts.amen, 'Амин.');
    });

    test('leaves a text that does not end so, and an Амин. in the middle', () {
      expect(splitAmen('Амин. И уште.').amen, isNull);
      expect(splitAmen('Светлина.').amen, isNull);
      expect(splitAmen('Амин.').amen, isNull);
    });
  });

  group('DropCapText', () {
    Future<void> pump(
      WidgetTester tester,
      String text, {
      double width = 300,
      double scale = 1,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(darkTheme: false),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: DropCapText(
                      text,
                      style: _body,
                      capColor: Colors.red,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('reads as one text to a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      final text = 'П${_words(40)}';
      await pump(tester, text);
      expect(find.bySemanticsLabel(text), findsOneWidget);
      handle.dispose();
    });

    testWidgets('lays out at several text scales without overflow', (
      tester,
    ) async {
      final text = 'П${_words(60)}';
      for (final scale in [1.0, 1.5, 2.0]) {
        await pump(tester, text, scale: scale);
        expect(tester.takeException(), isNull);
      }
      await pump(tester, 'Кратко.');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the cap is in the colour given, the body is not', (
      tester,
    ) async {
      await pump(tester, 'П${_words(60)}');
      final capText = tester.widget<Text>(find.text('П'));
      expect(capText.style!.color, Colors.red);
      expect(capText.style!.fontSize, greaterThan(20));
    });
  });
}
