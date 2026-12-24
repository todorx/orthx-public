import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/app_version.dart';

void main() {
  test('the version shown is the one in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([^+\s]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(kAppVersion, match!.group(1));
  });
}
