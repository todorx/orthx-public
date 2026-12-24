import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/data/once.dart';

void main() {
  test('callers at the same time share one run', () async {
    var runs = 0;
    final once = Once<int>(() async {
      runs++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return runs;
    });
    final results = await Future.wait([once(), once(), once()]);
    expect(results, [1, 1, 1]);
    expect(await once(), 1);
    expect(runs, 1);
  });

  test('a failed run is tried again on the next call', () async {
    var runs = 0;
    final once = Once<int>(() async {
      runs++;
      if (runs == 1) throw StateError('first open fails');
      return runs;
    });
    await expectLater(once(), throwsStateError);
    expect(await once(), 2);
  });
}
