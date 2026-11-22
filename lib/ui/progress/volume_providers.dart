import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/muscles.dart';
import '../../domain/volume.dart';
import '../routines/routines_screen.dart';

List<Muscle> _muscles(List<String> names) => [
  for (final n in names) ?Muscle.fromDb(n),
];

final thresholdsProvider = StreamProvider<Map<MuscleGroup, int?>>(
  (ref) => ref.watch(settingsRepoProvider).watchThresholds(),
);

/// Weekly sets per group across all routines (sets x times per week).
final plannedVolumeProvider = Provider<AsyncValue<Map<MuscleGroup, double>>>(
  (ref) => ref
      .watch(routinesProvider)
      .whenData(
        (routines) => plannedWeeklySets([
          for (final r in routines)
            for (final (item, ex) in r.items)
              PlannedItem(
                _muscles(ex.primaryMuscles),
                _muscles(ex.secondaryMuscles),
                item.targetSets,
                r.routine.timesPerWeek,
              ),
        ]),
      ),
);

/// Non-warm-up sets logged in the last 7 days (any workout), per group.
final actualVolumeProvider = StreamProvider<Map<MuscleGroup, double>>((ref) {
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  final q = db.select(db.workoutSets).join([
    innerJoin(
      db.exercises,
      db.exercises.id.equalsExp(db.workoutSets.exerciseId),
    ),
  ])..where(
    db.workoutSets.completedAt.isBiggerThanValue(
      now.subtract(const Duration(days: 7)),
    ),
  );
  return q.watch().map(
    (rows) => actualSets([
      for (final row in rows)
        LoggedSet(
          _muscles(row.readTable(db.exercises).primaryMuscles),
          _muscles(row.readTable(db.exercises).secondaryMuscles),
          row.readTable(db.workoutSets).isWarmup,
          row.readTable(db.workoutSets).completedAt,
        ),
    ], now: now),
  );
});
