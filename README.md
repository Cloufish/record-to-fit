# record_to_fit

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## SQLite / database setup

The database uses `drift` with `NativeDatabase` (from `drift/native.dart`).
The `sqlite3` package (3.x) loads native SQLite through its build hooks, so no
extra native library is needed:

- `sqlite3_flutter_libs` is intentionally **not** a dependency (it is an
  end-of-life stub). The Android debug APK still contains `libsqlite3.so` for
  arm64-v8a, armeabi-v7a and x86_64, produced by the hooks.
- In-memory tests (`AppDatabase.forTesting()`) run on Windows with plain
  `flutter test`; no `sqlite3.dll` on PATH is required.
- After editing tables in `lib/data/db.dart`, regenerate with
  `dart run build_runner build --delete-conflicting-outputs` (`db.g.dart` is
  committed).
