import 'water_point.dart';

abstract class LocalDatabase {
  Future<void> initialize();
  Future<List<Map<String, String>>> getUsers();
  Future<void> saveUser(Map<String, String> user);
  Future<List<WaterPoint>> getUserPoints();
  Future<void> saveUserPoint(WaterPoint point, {String? createdBy});
  Future<Set<String>> getSavedIds();
  Future<void> saveSavedIds(Set<String> ids);
}

LocalDatabase createLocalDatabase() => throw UnsupportedError(
  'No local database implementation for this platform.',
);
