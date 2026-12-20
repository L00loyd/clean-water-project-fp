import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../water_point.dart';
import 'seed_data.dart';

class DatabaseHelper {
  DatabaseHelper._privateConstructor();

  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'clean_water_database.db');

    debugPrint('DATABASE LOCATION: $path');

    return openDatabase(
      path,
      version: 3,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        debugPrint('Creating database tables...');

        await db.execute('''
          CREATE TABLE water_points (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            status TEXT NOT NULL,
            address TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            openingHours TEXT NOT NULL,
            description TEXT NOT NULL,
            waterQuality TEXT NOT NULL,
            facilities TEXT NOT NULL,
            lastVerified TEXT NOT NULL,
            createdBy TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE water_point_reports (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            water_point_id TEXT NOT NULL,
            report TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (water_point_id)
              REFERENCES water_points(id)
              ON DELETE CASCADE
          )
        ''');

        await _createUserTables(db);

        final batch = db.batch();

        for (final point in samplePoints) {
          batch.insert('water_points', point.toMap());
        }

        await batch.commit(noResult: true);

        debugPrint('Database tables created successfully.');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        debugPrint('Upgrading database from $oldVersion to $newVersion');

        if (oldVersion < 2) {
          await _createUserTables(db);
        }

        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE water_points ADD COLUMN createdBy TEXT',
          );
        }
      },
    );
  }

  // ---------------- USER TABLES ----------------

  Future<void> _createUserTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        phone TEXT NOT NULL,
        password TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS saved_water_points (
        user_email TEXT NOT NULL,
        water_point_id TEXT NOT NULL,
        PRIMARY KEY (user_email, water_point_id),
        FOREIGN KEY (user_email)
          REFERENCES users(email)
          ON DELETE CASCADE,
        FOREIGN KEY (water_point_id)
          REFERENCES water_points(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_session (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        user_email TEXT NOT NULL,
        FOREIGN KEY (user_email)
          REFERENCES users(email)
          ON DELETE CASCADE
      )
    ''');
  }

  // ---------------- WATER POINTS ----------------

  Future<List<WaterPoint>> getAllWaterPoints() async {
    final db = await database;

    final result = await db.query('water_points', orderBy: 'name ASC');

    debugPrint('Total water points: ${result.length}');

    return result.map((map) => WaterPoint.fromMap(map)).toList();
  }

  Future<WaterPoint?> getWaterPointById(String id) async {
    final db = await database;

    final result = await db.query(
      'water_points',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return WaterPoint.fromMap(result.first);
  }

  Future<int> insertWaterPoint(WaterPoint point) async {
    final db = await database;

    return db.insert(
      'water_points',
      point.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updateWaterPoint(WaterPoint point) async {
    final db = await database;

    return db.update(
      'water_points',
      point.toMap(),
      where: 'id = ?',
      whereArgs: [point.id],
    );
  }

  Future<int> deleteWaterPoint(String id) async {
    final db = await database;

    return db.delete('water_points', where: 'id = ?', whereArgs: [id]);
  }

  /// Counts the water points added by one specific user (matched by the
  /// owner's email stored in the createdBy column).
  Future<int> countWaterPointsAddedBy(String email) async {
    final db = await database;

    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM water_points WHERE createdBy = ?',
      [email.trim().toLowerCase()],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ---------------- WATER POINT REPORTS ----------------

  Future<int> insertReport({
    required String waterPointId,
    required String report,
  }) async {
    final db = await database;

    return db.insert('water_point_reports', {
      'water_point_id': waterPointId,
      'report': report,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> getReportsForWaterPoint(
    String waterPointId,
  ) async {
    final db = await database;

    return db.query(
      'water_point_reports',
      where: 'water_point_id = ?',
      whereArgs: [waterPointId],
      orderBy: 'created_at DESC',
    );
  }

  // ---------------- USER ACCOUNTS ----------------

  Future<int> insertUser({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final db = await database;

    final normalizedEmail = email.trim().toLowerCase();

    return db.insert('users', {
      'name': name.trim(),
      'email': normalizedEmail,
      'phone': phone.trim(),
      'password': password,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<Map<String, Object?>?> getUserByEmail(String email) async {
    final db = await database;

    final normalizedEmail = email.trim().toLowerCase();

    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return result.first;
  }

  // ---------------- SAVED WATER POINTS ----------------

  Future<Set<String>> getSavedWaterPointIds(String email) async {
    final db = await database;

    final result = await db.query(
      'saved_water_points',
      columns: ['water_point_id'],
      where: 'user_email = ?',
      whereArgs: [email.trim().toLowerCase()],
    );

    return result.map((row) => row['water_point_id'] as String).toSet();
  }

  /// Returns the full water points a user has saved (JOIN across the two
  /// tables, filtered with a bound parameter).
  Future<List<WaterPoint>> getSavedWaterPoints(String email) async {
    final db = await database;

    final result = await db.rawQuery(
      '''
      SELECT wp.*
      FROM water_points AS wp
      INNER JOIN saved_water_points AS sp ON sp.water_point_id = wp.id
      WHERE sp.user_email = ?
      ORDER BY wp.name ASC
      ''',
      [email.trim().toLowerCase()],
    );

    return result.map((map) => WaterPoint.fromMap(map)).toList();
  }

  Future<void> saveWaterPointForUser(String email, String waterPointId) async {
    final db = await database;

    await db.insert('saved_water_points', {
      'user_email': email.trim().toLowerCase(),
      'water_point_id': waterPointId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> removeSavedWaterPointForUser(
    String email,
    String waterPointId,
  ) async {
    final db = await database;

    await db.delete(
      'saved_water_points',
      where: 'user_email = ? AND water_point_id = ?',
      whereArgs: [email.trim().toLowerCase(), waterPointId],
    );
  }

  // ---------------- LOGIN SESSION ----------------

  Future<void> saveSession(String email) async {
    final db = await database;

    await db.insert('app_session', {
      'id': 1,
      'user_email': email.trim().toLowerCase(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getLoggedInEmail() async {
    final db = await database;

    final result = await db.query(
      'app_session',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return result.first['user_email'] as String?;
  }

  Future<void> clearSession() async {
    final db = await database;

    await db.delete('app_session', where: 'id = ?', whereArgs: [1]);
  }
}
