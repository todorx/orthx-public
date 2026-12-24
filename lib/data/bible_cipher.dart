import 'dart:typed_data';

/// Scrambles the bundled Bible database, so that unzipping the APK or IPA does
/// not hand over the Macedonian Bible Association's text as a SQLite file that
/// opens in any viewer.
///
/// Obfuscation, not security: the key ships inside the app, and someone who
/// decompiles it can undo this. It stops the easy copy, which is what the
/// bundled file used to allow.
///
/// XOR with a SplitMix64 keystream, so it is its own inverse: scrambling the
/// scrambled file gives back the original. tool/bible_cipher.dart runs it on a
/// file. Deliberately not dart:math's Random, whose sequence is not guaranteed
/// to stay the same across Dart releases -- an SDK upgrade would silently turn
/// the Bible into noise. Pure Dart, so the tool can import it without Flutter.
///
/// Changing the key or the algorithm means re-scrambling the asset: see
/// test/bible_cipher_test.dart, which fails if they fall out of step.
Uint8List scrambleBible(Uint8List input) {
  final out = Uint8List.fromList(input);
  var state = 0x3C6EF372A54FF53A;
  var word = 0;
  for (var i = 0; i < out.length; i++) {
    final shift = (i & 7) * 8;
    if (shift == 0) {
      // SplitMix64. Dart's native ints wrap at 64 bits, as the algorithm needs.
      state += 0x9E3779B97F4A7C15;
      var z = state;
      z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9;
      z = (z ^ (z >>> 27)) * 0x94D049BB133111EB;
      word = z ^ (z >>> 31);
    }
    out[i] ^= (word >>> shift) & 0xFF;
  }
  return out;
}

/// Whether [bytes] starts with SQLite's file header -- the check that the
/// asset unscrambled with the key it was scrambled with.
bool isSqliteFile(Uint8List bytes) {
  const header = 'SQLite format 3\u0000';
  if (bytes.length < header.length) return false;
  for (var i = 0; i < header.length; i++) {
    if (bytes[i] != header.codeUnitAt(i)) return false;
  }
  return true;
}
