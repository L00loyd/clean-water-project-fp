
import 'package:flutter/foundation.dart';

import 'database/database_helper.dart';
import 'water_point.dart';

// ---------------- WATER POINTS STORE ----------------

class PointsStore {
  /// Bumped after every create, update or delete. Screens that show water
  /// points listen to this and re-run their database query, so the list is
  /// always read from SQLite and never cached in memory.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void _changed() => revision.value++;

  /// Add a new water point.
  static Future<void> add(WaterPoint point) async {
    await DatabaseHelper.instance.insertWaterPoint(point);
    _changed();
  }

  /// Update an existing water point.
  static Future<void> update(WaterPoint point) async {
    final result = await DatabaseHelper.instance.updateWaterPoint(point);

    if (result == 0) {
      throw Exception('Water point not found.');
    }

    _changed();
  }

  /// Delete a water point.
  static Future<void> delete(String id) async {
    final result = await DatabaseHelper.instance.deleteWaterPoint(id);

    if (result == 0) {
      throw Exception('Water point not found.');
    }

    SavedStore.removeDeleted(id);
    _changed();
  }
}

// ---------------- SAVED WATER POINTS STORE ----------------

class SavedStore {
  static final ValueNotifier<Set<String>> ids =
      ValueNotifier<Set<String>>({});

  static String? _currentEmail;

  /// Load saved water points belonging to the logged-in user.
  static Future<void> loadForUser(String email) async {
    _currentEmail = email.trim().toLowerCase();

    final savedIds =
        await DatabaseHelper.instance.getSavedWaterPointIds(
      _currentEmail!,
    );

    ids.value = savedIds;
  }

  static bool isSaved(String id) {
    return ids.value.contains(id);
  }

  /// Save or remove a water point from favourites.
  static Future<void> toggle(String id) async {
    final email = _currentEmail;
    if (email == null) return;

    final next = {...ids.value};

    if (next.contains(id)) {
      await DatabaseHelper.instance
          .removeSavedWaterPointForUser(email, id);
      next.remove(id);
    } else {
      await DatabaseHelper.instance
          .saveWaterPointForUser(email, id);
      next.add(id);
    }

    ids.value = next;
  }

  /// Update saved list after a water point is deleted.
  static void removeDeleted(String id) {
    if (!ids.value.contains(id)) return;

    ids.value = {...ids.value}..remove(id);
  }

  /// Clear saved points when the user logs out.
  static void clear() {
    _currentEmail = null;
    ids.value = {};
  }
}

// ---------------- APP USER ----------------

class AppUser {
  final String name;
  final String email;

  const AppUser({
    required this.name,
    required this.email,
  });
}

// ---------------- USER STORE ----------------

class UserStore {
  static final ValueNotifier<AppUser?> current =
      ValueNotifier<AppUser?>(null);

  /// Restore the previous login session when the app starts.
  static Future<void> initialize() async {
    final email = await DatabaseHelper.instance.getLoggedInEmail();

    if (email == null) {
      current.value = null;
      SavedStore.clear();
      return;
    }

    final user = await DatabaseHelper.instance.getUserByEmail(email);

    if (user == null) {
      await DatabaseHelper.instance.clearSession();
      current.value = null;
      SavedStore.clear();
      return;
    }

    current.value = AppUser(
      name: user['name'] as String,
      email: user['email'] as String,
    );

    await SavedStore.loadForUser(email);
  }

  /// Check whether an account already exists.
  static Future<bool> isRegistered(String email) async {
    final user = await DatabaseHelper.instance.getUserByEmail(email);
    return user != null;
  }

  /// Authenticate a user using SQLite.
  static Future<Map<String, Object?>?> authenticate(
    String email,
    String password,
  ) async {
    final user = await DatabaseHelper.instance.getUserByEmail(email);

    if (user == null || user['password'] != password) {
      return null;
    }

    return user;
  }

  /// Save the login session and update the current user.
  static Future<void> login(String email, {String? name}) async {
    final normalizedEmail = email.trim().toLowerCase();

    final user =
        await DatabaseHelper.instance.getUserByEmail(normalizedEmail);

    if (user == null) {
      throw Exception('User account not found.');
    }

    await DatabaseHelper.instance.saveSession(normalizedEmail);

    current.value = AppUser(
      name: name ?? user['name'] as String,
      email: normalizedEmail,
    );

    await SavedStore.loadForUser(normalizedEmail);
  }

  /// Log out without deleting the registered account.
  static Future<void> logout() async {
    await DatabaseHelper.instance.clearSession();

    current.value = null;
    SavedStore.clear();
  }
}
