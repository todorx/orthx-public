import 'dart:io';

import 'package:pravoslaven/data/bible_cipher.dart';

/// Scrambles a Bible database for bundling, or unscrambles the bundled one to
/// inspect or replace it -- the same operation does both.
///
///   dart run tool/bible_cipher.dart <input> <output>
///
/// A new edition from the Macedonian Bible Association: scramble its SQLite file into
/// assets/db/mk_bible.dat and bump BibleRepository._assetVersion so installed
/// copies are replaced.
void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: dart run tool/bible_cipher.dart <input> <output>');
    exit(64);
  }
  final input = File(args[0]).readAsBytesSync();
  File(args[1]).writeAsBytesSync(scrambleBible(input));
}
