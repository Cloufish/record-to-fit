import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/muscle_volume.dart';

/// A half-open local time range [from, to).
typedef TimeRange = (DateTime, DateTime);

/// Re-emits whenever any workout or set changes.
Stream<void> _trainingChanges(AppDatabase db) => db
    .customSelect('SELECT 1', readsFrom: {db.workouts, db.workoutSets})
    .watch();

/// Sets (warm-ups included) logged in [range], with their muscles.
final rangeSetsProvider = StreamProvider.autoDispose
    .family<List<MuscleSet>, TimeRange>((ref, range) {
      final repo = ref.watch(workoutRepoProvider);
      return _trainingChanges(ref.watch(databaseProvider)).asyncMap(
        (_) async => [
          for (final (s, e) in await repo.setsBetween(range.$1, range.$2))
            MuscleSet.from(s, e),
        ],
      );
    });

/// Finished workouts started in [range].
final rangeWorkoutsProvider = StreamProvider.autoDispose
    .family<List<Workout>, TimeRange>((ref, range) {
      final repo = ref.watch(workoutRepoProvider);
      return _trainingChanges(ref.watch(databaseProvider))
          .asyncMap((_) => repo.finishedWorkoutsBetween(range.$1, range.$2));
    });
