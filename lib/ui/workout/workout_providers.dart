import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/plates.dart';
import '../../domain/prefill.dart';
import '../../domain/units.dart';
import '../../domain/workout_session.dart';

/// The user's weight unit. Widgets that seed fields from it must wait for the
/// resolved value (`.value`/`when`) rather than assume a default.
final weightUnitProvider = StreamProvider<WeightUnit>(
  (ref) => ref.watch(settingsRepoProvider).watchWeightUnit(),
);

/// Bar weights and plate stock in the user's unit (follows unit changes).
final plateConfigProvider = StreamProvider<PlateConfig>((ref) async* {
  final unit = await ref.watch(weightUnitProvider.future);
  yield* ref.watch(settingsRepoProvider).watchPlateConfig(unit);
});

/// The unfinished workout, if any. Refreshes whenever the in-memory session
/// starts or ends; invalidate it after changing the database directly.
final unfinishedWorkoutProvider = FutureProvider<Workout?>((ref) {
  ref.watch(workoutSessionProvider.select((s) => s.workoutId));
  return ref.watch(workoutRepoProvider).unfinished();
});

final workoutHistoryProvider = StreamProvider<List<Workout>>(
  (ref) => ref.watch(workoutRepoProvider).watchHistory(),
);

/// Live set count, so History never shows a stale number after edits.
final workoutSetCountProvider = StreamProvider.family<int, int>((ref, workoutId) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.workoutSets)
        ..where((s) => s.workoutId.equals(workoutId)))
      .watch()
      .map((rows) => rows.length);
});

/// Sets of the exercise from its last finished session (for "Last time").
final lastSessionProvider =
    FutureProvider.family<List<WorkoutSet>, (String, int)>(
      (ref, key) => ref
          .watch(workoutRepoProvider)
          .lastSessionSets(key.$1, excludeWorkoutId: key.$2),
    );

/// Progression hint preferences; wait for the resolved value before seeding.
final progressionSettingsProvider = StreamProvider<ProgressionSettings>(
  (ref) => ref.watch(settingsRepoProvider).watchProgressionSettings(),
);
