# Clean Water Map

## Local database

The app uses **sqflite with SQLite** on native platforms. It is embedded, works
offline, and fits the app's local-first storage needs without requiring a
Firestore project or network connection. The native `DatabaseHelper` owns
database initialization and all SQL queries. The web build keeps its existing
SharedPreferences-backed implementation because sqflite is not available in
the browser.

The database contains users and water points. A water point's optional
`created_by` references the user's email; deleting that user leaves the point
available but clears its owner. `saved_points` continues to store locally
saved point IDs.

```sql
CREATE TABLE users (
  email TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  phone TEXT NOT NULL,
  password TEXT NOT NULL
);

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
);

CREATE TABLE saved_points (
  id TEXT PRIMARY KEY
);
```

`WaterPoint` is the persistence model. Its `toMap()` and `fromMap()` methods
convert between Dart values and database-compatible maps. Database operations
are implemented in `lib/local_database_native.dart`; platform selection and
the persistence interface are in `lib/local_database.dart` and
`lib/local_database_stub.dart`.
