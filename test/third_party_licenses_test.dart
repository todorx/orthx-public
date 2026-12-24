import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/services/third_party_licenses.dart';

/// Every asset is a line naming it, so no real file is needed.
class _Bundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode('licence of $key')));

  @override
  Future<T> loadStructuredData<T>(
    String key,
    Future<T> Function(String value) parser,
  ) async => parser('licence of $key');
}

Future<Set<String>> _packages() async => {
  for (final entry in await LicenseRegistry.licenses.toList())
    ...entry.packages,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the voice licences are listed on the phones that ship the voice',
    () async {
      // A platform without the voice adds nothing.
      registerReadAloudLicenses(
        platform: TargetPlatform.windows,
        bundle: _Bundle(),
      );
      registerReadAloudLicenses(
        platform: TargetPlatform.macOS,
        bundle: _Bundle(),
      );
      expect(await _packages(), isNot(contains('Suze')));

      // Android ships the same engine and voice as iOS, so it lists them too.
      registerReadAloudLicenses(
        platform: TargetPlatform.android,
        bundle: _Bundle(),
      );
      final packages = await _packages();
      for (final name in [
        'RHVoice',
        'RHVoice Macedonian',
        'Suze',
        'Boost',
        'RapidXml',
      ]) {
        expect(packages, contains(name));
      }
    },
  );
}
