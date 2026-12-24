import '../../models/orthocal.dart';
import 'lectionary_loader.dart';
import 'slavic_day.dart';

/// Offline interpreter for the orthocal.info `/api/slavic/julian/{y}/{m}/{d}/`
/// endpoint, built from the published orthocal-python source (MIT) and its
/// bundled lectionary fixtures.
class OrthocalOfflineEngine {
  static Future<OrthocalDay?> dayFor(int year, int month, int day) async {
    try {
      final data = await LectionaryLoader.instance();
      return SlavicDay.createSync(data, year, month, day).toOrthocalDay();
    } catch (_) {
      return null;
    }
  }

  static Future<void> warmup() => LectionaryLoader.instance();
}
