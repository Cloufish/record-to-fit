import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/progress/volume_providers.dart';

void main() {
  test('sets logged after the provider was built are counted', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    await db.into(db.exercises).insert(
          ExercisesCompanion.insert(
            id: 'a',
            name: 'Bench',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final wid = await db.into(db.workouts).insert(
          WorkoutsCompanion.insert(startedAt: DateTime.now()),
        );
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      appDocsDirProvider.overrideWithValue(Directory.systemTemp),
    ]);
    addTearDown(container.dispose);

    final emissions = <double>[];
    final sub = container.listen(actualVolumeProvider, (_, next) {
      final v = next.value;
      if (v != null) emissions.add(v[MuscleGroup.chest]!);
    });
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(milliseconds: 100));
    // drift stores seconds; wait so truncation cannot hide a stale `now`.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await db.into(db.workoutSets).insert(
          WorkoutSetsCompanion.insert(
            workoutId: wid,
            exerciseId: 'a',
            exerciseOrder: 0,
            setIndex: 0,
            setType: SetType.weightReps,
            completedAt: DateTime.now(),
          ),
        );
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(emissions.last, 1);
  });
}
