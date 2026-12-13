import 'package:flutter/foundation.dart';

import 'local_database.dart';
import 'water_point.dart';

class PointsStore {
  static final ValueNotifier<List<WaterPoint>> points =
      ValueNotifier<List<WaterPoint>>(List.of(samplePoints));

  static final LocalDatabase _database = createLocalDatabase();

  static Future<void> initialize() async {
    await _database.initialize();
    final savedPoints = await _database.getUserPoints();
    points.value = [...samplePoints, ...savedPoints];
  }

  static Future<void> add(WaterPoint p) async {
    points.value = [...points.value, p];
    await _database.saveUserPoint(
      p,
      createdBy: UserStore.current.value?.email.toLowerCase(),
    );
  }

  /// Points added by the user in this session.
  static List<WaterPoint> get userAdded =>
      points.value.where((p) => p.id.startsWith('user_')).toList();
}

class SavedStore {
  static final ValueNotifier<Set<String>> ids = ValueNotifier<Set<String>>({
    'wp1',
    'wp4',
  });

  static Future<void> initialize() async {
    ids.value = await PointsStore._database.getSavedIds();
  }

  static bool isSaved(String id) => ids.value.contains(id);

  static Future<void> toggle(String id) async {
    final next = {...ids.value};
    if (!next.add(id)) next.remove(id);
    ids.value = next;
    await PointsStore._database.saveSavedIds(next);
  }
}

class AppUser {
  final String name;
  final String email;
  const AppUser({required this.name, required this.email});
}

class RegisteredUser {
  final String name;
  final String phone;
  final String password;
  const RegisteredUser({
    required this.name,
    required this.phone,
    required this.password,
  });
}

class UserStore {
  /// null = nobody logged in
  static final ValueNotifier<AppUser?> current = ValueNotifier<AppUser?>(null);

  /// key = lowercase email
  static final Map<String, RegisteredUser> registered = {};

  static Future<void> initialize() async {
    for (final row in await PointsStore._database.getUsers()) {
      final email = row['email']!.toLowerCase();
      registered[email] = RegisteredUser(
        name: row['name']!,
        phone: row['phone']!,
        password: row['password']!,
      );
    }
  }

  static bool isRegistered(String email) =>
      registered.containsKey(email.trim().toLowerCase());

  /// Returns the user if email + password match, otherwise null.
  static RegisteredUser? authenticate(String email, String password) {
    final user = registered[email.trim().toLowerCase()];
    if (user == null || user.password != password) return null;
    return user;
  }

  static Future<void> register(String email, RegisteredUser user) async {
    registered[email.trim().toLowerCase()] = user;
    await PointsStore._database.saveUser({
      'email': email.trim().toLowerCase(),
      'name': user.name,
      'phone': user.phone,
      'password': user.password,
    });
  }

  static void login(String email, {String? name}) {
    current.value = AppUser(name: name ?? email.split('@').first, email: email);
  }

  static void logout() => current.value = null;
}
