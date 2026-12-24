import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/theme/word_fit_text.dart';

/// A word wider than its line must shrink, not break in the middle. The test
/// font gives every letter the width of its size, so "декември" at 60 is 480
/// wide, more than the 400 it is given.
void main() {
  const style = TextStyle(fontSize: 60, height: 1);

  Future<Size> sizeOf(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 400, child: child),
        ),
      ),
    );
    return tester.getSize(find.byType(Text).last);
  }

  testWidgets('a plain Text breaks the word, which is the problem', (
    tester,
  ) async {
    final size = await sizeOf(tester, const Text('декември', style: style));
    expect(size.height, greaterThan(60 * 1.5));
  });

  testWidgets('WordFitText keeps the word whole on one line', (tester) async {
    final size = await sizeOf(
      tester,
      const WordFitText('декември', style: style),
    );
    expect(size.height, lessThan(60 * 1.5));
    expect(size.width, lessThanOrEqualTo(400));
  });

  testWidgets('still wraps between words and leaves a fitting word alone', (
    tester,
  ) async {
    final size = await sizeOf(
      tester,
      const WordFitText(
        '9 декември',
        style: TextStyle(fontSize: 40, height: 1),
      ),
    );
    // "декември" is 320 at 40, so nothing shrinks; "9 декември" is 400 and
    // 40 wide fits one line, so the height is one line.
    expect(size.height, 40);
  });

  testWidgets('never shrinks below the minimum scale', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 100,
            child: WordFitText(
              'декември',
              style: TextStyle(fontSize: 60, height: 1),
              minScale: 0.5,
            ),
          ),
        ),
      ),
    );
    final text = tester.widget<Text>(find.byType(Text).last);
    expect(text.style!.fontSize, 30);
  });
}
