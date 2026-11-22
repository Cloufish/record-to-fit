import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db.dart';
import 'exercise_repo.dart';
import 'measurement_repo.dart';
import 'photo_repo.dart';
import 'routine_repo.dart';
import 'settings_repo.dart';
import 'workout_repo.dart';

/// Must be overridden in `main()` (and in tests).
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

/// App documents directory; must be overridden in `main()` (and in tests).
final appDocsDirProvider = Provider<Directory>(
  (ref) => throw UnimplementedError('appDocsDirProvider must be overridden'),
);

final exerciseRepoProvider = Provider<ExerciseRepo>(
  (ref) =>
      ExerciseRepo(ref.watch(databaseProvider), ref.watch(appDocsDirProvider)),
);

final routineRepoProvider = Provider<RoutineRepo>(
  (ref) => RoutineRepo(ref.watch(databaseProvider)),
);

final settingsRepoProvider = Provider<SettingsRepo>(
  (ref) => SettingsRepo(ref.watch(databaseProvider)),
);

/// Clock used by workout logging; overridden in tests for determinism.
final workoutClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final workoutRepoProvider = Provider<WorkoutRepo>(
  (ref) => WorkoutRepo(
    ref.watch(databaseProvider),
    now: ref.watch(workoutClockProvider),
  ),
);

final measurementRepoProvider = Provider<MeasurementRepo>(
  (ref) => MeasurementRepo(ref.watch(databaseProvider)),
);

/// App cache directory (`getTemporaryDirectory()`); overridden in `main()`.
/// Camera captures land here and are deleted after being copied.
final photoCacheDirProvider = Provider<Directory>(
  (ref) => Directory.systemTemp,
);

final photoRepoProvider = Provider<PhotoRepo>(
  (ref) => PhotoRepo(
    ref.watch(databaseProvider),
    ref.watch(appDocsDirProvider),
    cacheDir: ref.watch(photoCacheDirProvider),
  ),
);

/// Runs after a successful backup import (the library has been re-seeded and
/// the DB replaced). Later features (e.g. the reminders scheduler) override
/// this to rebuild their state.
final afterImportProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);
