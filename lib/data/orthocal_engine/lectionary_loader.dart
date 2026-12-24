import 'package:flutter/services.dart' show rootBundle;

import 'lectionary_bundle.dart';

/// Flutter asset loader for the bundled lectionary.
class LectionaryLoader {
  static Future<LectionaryData>? _instance;

  static Future<LectionaryData> instance() => _instance ??= _load();

  static Future<LectionaryData> _load() async {
    final raw = await rootBundle.loadString(LectionaryData.assetPath);
    return LectionaryData.parse(raw);
  }
}
