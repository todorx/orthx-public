import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/bible.dart';
import 'bible_cipher.dart';
import 'once.dart';

/// Read-only access to the bundled Macedonian Bible SQLite database.
class BibleRepository {
  BibleRepository._();

  static const int _assetVersion = 1;

  /// The open database, shared by every caller.
  static final Once<Database> _getDatabase = Once(_openDatabase);

  static Future<Database> _openDatabase() async {
    // The unscrambled copy lives in the temp folder (code_cache on Android,
    // tmp on iOS), which no backup includes; the databases folder went into
    // Google and iCloud backups, where the plain text could be opened. If the
    // OS clears it, it is unscrambled again on next use.
    final databasesPath = await getDatabasesPath();
    await _deleteIfExists(p.join(databasesPath, 'mk_bible_database_direct.db'));
    await _deleteIfExists(
      p.join(databasesPath, 'mk_bible_database_direct.version'),
    );
    final cachePath = Directory.systemTemp.path;
    final dbPath = p.join(cachePath, 'mk_bible_database_direct.db');
    final versionPath = p.join(cachePath, 'mk_bible_database_direct.version');
    final dbFile = File(dbPath);
    final versionFile = File(versionPath);
    final installedVersion =
        await versionFile.exists()
            ? int.tryParse((await versionFile.readAsString()).trim()) ?? 0
            : 0;
    if (!await dbFile.exists() || installedVersion < _assetVersion) {
      final dir = dbFile.parent;
      if (!await dir.exists()) await dir.create(recursive: true);
      // Bundled scrambled (see bible_cipher.dart); only this private copy is
      // plain SQLite, which the OS keeps from other apps and the user.
      final data = await rootBundle.load('assets/db/mk_bible.dat');
      final scrambled = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      // Ten megabytes of XOR, off the UI isolate so the page does not stall.
      final bytes = await Isolate.run(() => scrambleBible(scrambled));
      if (!isSqliteFile(bytes)) {
        // Refuse rather than write noise and mark it installed.
        throw StateError('Bible asset did not unscramble to a SQLite file');
      }
      await dbFile.writeAsBytes(bytes, flush: true);
      await versionFile.writeAsString('$_assetVersion', flush: true);
    }
    return openDatabase(dbPath, readOnly: true);
  }

  static Future<void> _deleteIfExists(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  static Future<List<Book>> getBooks() async {
    final db = await _getDatabase();
    final rows = await db.rawQuery(
      'SELECT book_number, short_name, long_name, book_color, sorting_order '
      'FROM books ORDER BY sorting_order ASC',
    );
    return rows.map(Book.fromMap).toList();
  }

  static Future<Book?> getBook(int bookNumber) async {
    final db = await _getDatabase();
    final rows = await db.rawQuery(
      'SELECT book_number, short_name, long_name, book_color, sorting_order '
      'FROM books WHERE book_number = ? LIMIT 1',
      [bookNumber],
    );
    if (rows.isEmpty) return null;
    return Book.fromMap(rows.first);
  }

  static Future<List<int>> getChaptersForBook(int bookNumber) async {
    final db = await _getDatabase();
    final rows = await db.rawQuery(
      'SELECT DISTINCT chapter FROM verses WHERE book_number = ? ORDER BY chapter ASC',
      [bookNumber],
    );
    return rows.map((r) => r['chapter'] as int).toList();
  }

  /// The chapters of every book at once (one query, about 1200 rows), so the
  /// picker and the previous/next buttons need not ask the database again.
  static Future<Map<int, List<int>>> getAllChapters() async {
    final db = await _getDatabase();
    final rows = await db.rawQuery(
      'SELECT DISTINCT book_number, chapter FROM verses '
      'ORDER BY book_number ASC, chapter ASC',
    );
    final byBook = <int, List<int>>{};
    for (final r in rows) {
      byBook
          .putIfAbsent(r['book_number'] as int, () => <int>[])
          .add(r['chapter'] as int);
    }
    return byBook;
  }

  static Future<List<Verse>> getVerses(int bookNumber, int chapter) async {
    final db = await _getDatabase();
    final rows = await db.rawQuery(
      'SELECT book_number, chapter, verse, text FROM verses '
      'WHERE book_number = ? AND chapter = ? ORDER BY verse ASC',
      [bookNumber, chapter],
    );
    return rows
        .map(
          (r) => Verse.fromMap({
            ...r,
            'text': cleanVerseText(r['text'] as String? ?? ''),
          }),
        )
        .toList();
  }

  static Future<List<Story>> getStories(int bookNumber, int chapter) async {
    final db = await _getDatabase();
    final rows = await db.rawQuery(
      'SELECT book_number, chapter, verse, order_if_several, title FROM stories '
      'WHERE book_number = ? AND chapter = ? ORDER BY verse ASC',
      [bookNumber, chapter],
    );
    final stories = <Story>[];
    for (final row in rows) {
      final title = _cleanStoryTitle(row['title'] as String? ?? '');
      if (title.isEmpty) continue;
      stories.add(Story.fromMap({...row, 'title': title}));
    }
    return stories;
  }

  static Future<List<Verse>> searchVerses(String query) async {
    final db = await _getDatabase();
    final rows = await db.rawQuery(
      'SELECT book_number, chapter, verse, text FROM verses '
      'WHERE text LIKE ? LIMIT 150',
      ['%$query%'],
    );
    return rows
        .map(
          (r) => Verse.fromMap({
            ...r,
            'text': cleanVerseText(r['text'] as String? ?? ''),
          }),
        )
        .toList();
  }

  /// Matches story titles that are pure scripture references, e.g.
  /// "(130 29:21-25)" or "(140 1:14-17; 140 9:13-28)".
  static final RegExp _referenceOnlyTitle = RegExp(r'^\(\d+ [0-9:,;\-\s]+\)$');

  static String _cleanStoryTitle(String title) {
    final cleaned =
        title
            .replaceAll(RegExp(r'<[^>]*>'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
    return _referenceOnlyTitle.hasMatch(cleaned) ? '' : cleaned;
  }

  /// Strips OSIS-like markup from verse text:
  /// - `<f>[n]</f>` / `<n>[n]</n>` footnote markers are removed entirely
  ///   (their content is only a marker number);
  /// - `<e>...</e>` section headings are kept, on their own line;
  /// - any other tags are stripped, keeping their content;
  /// - soft hyphens (U+00AD) from the source are removed;
  /// - a space left before punctuation by a removed marker is closed up.
  @visibleForTesting
  static String cleanVerseText(String text) {
    return text
        .replaceAll('<pb/>', ' ')
        .replaceAll(
          RegExp(r'<\s*[fn]\s*>.*?<\s*/\s*[fn]\s*>', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'<\s*e\s*>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<\s*/\s*e\s*>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('\u00ad', '')
        // replaceAll does not expand $1: it wrote a literal "$1" in place of
        // the punctuation, in 92 verses.
        .replaceAllMapped(RegExp(r'\s+([,.;:!?])'), (m) => m[1]!)
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r' ?\n ?'), '\n')
        .trim();
  }
}
