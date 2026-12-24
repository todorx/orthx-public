import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'once.dart';

class AppDatabase {
  AppDatabase._();

  /// The open database, shared by every caller.
  static final Once<Database> _getDatabase = Once(_openDatabase);

  static Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, 'pravoslaven_database.db');
    final db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE favorite_prayers ('
          'prayerId TEXT PRIMARY KEY, '
          'savedAt INTEGER NOT NULL)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('DROP TABLE IF EXISTS spiritual_notes');
        }
      },
    );
    return db;
  }

  static Future<Set<String>> getFavoritePrayerIds() async {
    final db = await _getDatabase();
    final rows = await db.query('favorite_prayers', orderBy: 'savedAt DESC');
    return rows.map((r) => r['prayerId'] as String).toSet();
  }

  static Future<void> insertFavorite(String id) async {
    final db = await _getDatabase();
    await db.insert('favorite_prayers', {
      'prayerId': id,
      'savedAt': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> deleteFavorite(String id) async {
    final db = await _getDatabase();
    await db.delete('favorite_prayers', where: 'prayerId = ?', whereArgs: [id]);
  }
}
