import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'local_database_stub.dart';
import 'water_point.dart';

class DatabaseHelper implements LocalDatabase {
  late final SharedPreferencesAsync _preferences;

  @override
  Future<void> initialize() async {
    _preferences = SharedPreferencesAsync();
  }

  @override
  Future<List<Map<String, String>>> getUsers() async {
    final raw = await _preferences.getString('users');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return [for (final item in decoded) Map<String, String>.from(item as Map)];
  }

  @override
  Future<void> saveUser(Map<String, String> user) async {
    final users = await getUsers();
    users.removeWhere((item) => item['email'] == user['email']);
    users.add(user);
    await _preferences.setString('users', jsonEncode(users));
  }

  @override
  Future<List<WaterPoint>> getUserPoints() async {
    final raw = await _preferences.getString('user_points');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return [
      for (final item in decoded)
        WaterPoint.fromMap(Map<String, Object?>.from(item as Map)),
    ];
  }

  @override
  Future<void> saveUserPoint(WaterPoint point, {String? createdBy}) async {
    final points = await getUserPoints();
    points.removeWhere((item) => item.id == point.id);
    points.add(point);
    await _preferences.setString(
      'user_points',
      jsonEncode([
        for (final item in points)
          {
            ...item.toMap(),
            if (item.id == point.id) 'created_by': createdBy ?? point.createdBy,
          },
      ]),
    );
  }

  @override
  Future<Set<String>> getSavedIds() async {
    final raw = await _preferences.getString('saved_ids');
    if (raw == null || raw.isEmpty) return {};
    return (jsonDecode(raw) as List<dynamic>).cast<String>().toSet();
  }

  @override
  Future<void> saveSavedIds(Set<String> ids) async {
    await _preferences.setString('saved_ids', jsonEncode(ids.toList()));
  }
}

LocalDatabase createLocalDatabase() => DatabaseHelper();
