import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'local_database_stub.dart';
import 'water_point.dart';

class DatabaseHelper implements LocalDatabase {
  Database? _database;

  @override
  Future<void> initialize() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    _database = await databaseFactory.openDatabase(
      'clean_water_map.db',
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (database) => database.execute('PRAGMA foreign_keys = ON'),
        onCreate: (database, version) async {
          await database.execute('''
            CREATE TABLE users (
              email TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              phone TEXT NOT NULL,
              password TEXT NOT NULL
            )
          ''');
          await database.execute('''
            CREATE TABLE water_points (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              type TEXT NOT NULL,
              status TEXT NOT NULL,
              address TEXT NOT NULL,
              latitude REAL NOT NULL,
              longitude REAL NOT NULL,
              opening_hours TEXT NOT NULL,
              description TEXT NOT NULL,
              water_quality TEXT NOT NULL,
              facilities TEXT NOT NULL,
              last_verified TEXT NOT NULL,
              created_by TEXT REFERENCES users(email) ON DELETE SET NULL
            )
          ''');
          await database.execute('''
            CREATE TABLE saved_points (
              id TEXT PRIMARY KEY
            )
          ''');
        },
        onUpgrade: (database, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await database.execute(
              'ALTER TABLE water_points ADD COLUMN created_by TEXT '
              'REFERENCES users(email) ON DELETE SET NULL',
            );
          }
        },
      ),
    );
  }

  @override
  Future<List<Map<String, String>>> getUsers() async {
    final rows = await _database!.query('users');
    return [
      for (final row in rows)
        {
          'email': row['email'] as String,
          'name': row['name'] as String,
          'phone': row['phone'] as String,
          'password': row['password'] as String,
        },
    ];
  }

  @override
  Future<void> saveUser(Map<String, String> user) async {
    await _database!.insert(
      'users',
      user,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<WaterPoint>> getUserPoints() async {
    final rows = await _database!.query('water_points');
    return [
      for (final row in rows)
        WaterPoint.fromMap(Map<String, Object?>.from(row)),
    ];
  }

  @override
  Future<void> saveUserPoint(WaterPoint point, {String? createdBy}) async {
    await _database!.insert('water_points', {
      ...point.toMap(),
      'created_by': createdBy ?? point.createdBy,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<Set<String>> getSavedIds() async {
    final rows = await _database!.query('saved_points');
    return {for (final row in rows) row['id'] as String};
  }

  @override
  Future<void> saveSavedIds(Set<String> ids) async {
    await _database!.transaction((txn) async {
      await txn.delete('saved_points');
      for (final id in ids) {
        await txn.insert('saved_points', {'id': id});
      }
    });
  }
}

LocalDatabase createLocalDatabase() => DatabaseHelper();
