import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/data/bible_cipher.dart';

/// If the cipher and the bundled asset fall out of step -- a changed key, a
/// "tidied" algorithm, an asset scrambled with an old build -- the Bible tab
/// opens empty on every device. This is the only place that notices first.
void main() {
  final asset = File('assets/db/mk_bible.dat').readAsBytesSync();

  test('the bundled asset is not a readable SQLite file', () {
    expect(isSqliteFile(asset), isFalse);
  });

  test('the bundled asset unscrambles to the Bible database', () {
    expect(isSqliteFile(scrambleBible(asset)), isTrue);
  });

  test('scrambling is its own inverse', () {
    final sample = Uint8List.fromList(List.generate(1001, (i) => i * 7));
    final scrambled = scrambleBible(sample);
    expect(scrambled, isNot(sample));
    expect(scrambleBible(scrambled), sample);
  });
}
