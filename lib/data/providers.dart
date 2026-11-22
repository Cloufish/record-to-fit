import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db.dart';
import 'exercise_repo.dart';
import 'routine_repo.dart';
import 'settings_repo.dart';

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
