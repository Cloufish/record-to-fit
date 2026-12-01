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
            for (final (item, ex) in [
              ...r.items,
              for (final (_, linked) in r.blocks) ...linked.items,
            ])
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
///
/// The query bound is generous (8 days, per subscription); [actualSets]
/// applies the exact window against a fresh `now` on every emission.
final actualVolumeProvider =
    StreamProvider.autoDispose<Map<MuscleGroup, double>>((ref) {
      final db = ref.watch(databaseProvider);
      final q =
          db.select(db.workoutSets).join([
            innerJoin(
              db.exercises,
              db.exercises.id.equalsExp(db.workoutSets.exerciseId),
            ),
          ])..where(
            db.workoutSets.completedAt.isBiggerThanValue(
              DateTime.now().subtract(const Duration(days: 8)),
            ),
          );
      return q.watch().map((rows) {
        final logged = <LoggedSet>[];
        for (final row in rows) {
          final ex = row.readTable(db.exercises);
          final set = row.readTable(db.workoutSets);
          logged.add(
            LoggedSet(
              _muscles(ex.primaryMuscles),
              _muscles(ex.secondaryMuscles),
              set.isWarmup,
              set.completedAt,
            ),
          );
        }
        return actualSets(logged, now: DateTime.now());
      });
    });
