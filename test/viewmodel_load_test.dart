import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/data/orthocal_engine/orthocal_engine.dart';
import 'package:pravoslaven/data/saint_repository.dart';
import 'package:pravoslaven/models/orthocal.dart';
import 'package:pravoslaven/viewmodels/pravoslaven_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('mk'));
  setUp(() => SharedPreferences.setMockInitialValues({}));
  saintNameTests();

  OrthocalDay dayOf(int m, int d) =>
      OrthocalDay(year: 2026, month: m, day: d, weekday: 1);

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  test('an older day finishing last does not replace the newer one', () async {
    final pending = <int, Completer<OrthocalDay?>>{};
    final vm = PravoslavenViewModel(
      loadDay:
          (y, m, d) =>
              (pending[y * 10000 + m * 100 + d] = Completer<OrthocalDay?>())
                  .future,
    );
    // Let the constructor's own first load start, and finish it.
    final now = DateTime.now();
    final today = now.year * 10000 + now.month * 100 + now.day;
    for (var i = 0; i < 200 && !pending.containsKey(today); i++) {
      await settle();
    }
    pending.remove(today)?.complete(dayOf(1, 1));
    await settle();
    vm.selectDate(DateTime(2026, 3, 1));
    vm.selectDate(DateTime(2026, 3, 2));
    pending[20260302]!.complete(dayOf(2, 17));
    await settle();
    pending[20260301]!.complete(dayOf(2, 16));
    await settle();
    expect(vm.orthocalState.kind, OrthocalUiStateKind.success);
    expect(vm.orthocalState.day?.day, 17);
  });

  test('a failing load shows the error, not the spinner', () async {
    final vm = PravoslavenViewModel(
      loadDay: (y, m, d) async => throw StateError('broken lectionary'),
    );
    await settle();
    await vm.loadOrthocalData(DateTime(2026, 3, 1));
    expect(vm.orthocalState.kind, OrthocalUiStateKind.error);
  });
}

void saintNameTests() {
  test(
    'every lectionary name of 2026 and 2027 has a Macedonian name',
    () async {
      final repository = await SaintRepository.load();
      final missing = <String>{};
      for (
        var d = DateTime(2026);
        d.year < 2028;
        d = DateTime(d.year, d.month, d.day + 1)
      ) {
        final day = await OrthocalOfflineEngine.dayFor(d.year, d.month, d.day);
        for (final name in day?.saints ?? const <String>[]) {
          if (repository.lectionaryName(name) == null) missing.add(name);
        }
      }
      expect(missing, isEmpty);
    },
  );

  test('a name with no translation is left to be shown as it is', () async {
    final repository = await SaintRepository.load();
    const name = 'Ven. Martyr Saints of the Annunciation, archdeacon';
    expect(repository.lectionaryName(name), isNull);
    expect(repository.lectionarySaint(name), isNull);
    // A closing parenthesis, a repose year, is not part of the title.
    expect(
      repository.lectionaryName('Ven. John Cassian (1959)'),
      repository.lectionaryName('Ven. John Cassian'),
    );
  });
}
