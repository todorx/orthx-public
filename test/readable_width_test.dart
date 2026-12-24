import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/theme/readable_width.dart';

void main() {
  Future<Size> measure(WidgetTester tester, Size display) async {
    tester.view.physicalSize = display;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late Size seen;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadableWidth(
          child: Builder(
            builder: (context) {
              seen = MediaQuery.sizeOf(context);
              return const SizedBox.expand(key: Key('content'));
            },
          ),
        ),
      ),
    );
    expect(seen.width, tester.getSize(find.byKey(const Key('content'))).width);
    return tester.getSize(find.byKey(const Key('content')));
  }

  testWidgets('a phone keeps its full width', (tester) async {
    final size = await measure(tester, const Size(440, 956));
    expect(size, const Size(440, 956));
  });

  testWidgets('an iPad gets a centred readable column', (tester) async {
    final size = await measure(tester, const Size(1032, 1376));
    expect(size, const Size(ReadableWidth.maxWidth, 1376));
    final left = tester.getTopLeft(find.byKey(const Key('content'))).dx;
    expect(left, (1032 - ReadableWidth.maxWidth) / 2);
  });
}
