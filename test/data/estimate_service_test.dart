import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/estimate_service.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/workout_session.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo routines;
  late int routineId;
  var clock = DateTime(2026, 3, 1, 10);

  // 3 sets x 30 s + 3 x 90 s rest - 90 s = 270 s for one default line.
  const base = 270;

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        workoutClockProvider.overrideWithValue(() => clock),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<String?> setting(String key) async => (await (db.select(
    db.settings,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  setUp(() async {
    clock = DateTime(2026, 3, 1, 10);
    db = AppDatabase.forTesting();
    await db
        .into(db.exercises)
        .insert(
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
    routines = RoutineRepo(db);
    routineId = await routines.create('Push');
    await routines.addExercise(routineId, 'a');
  });
  tearDown(() => db.close());

  const v = SetValues(weightKg: 60, reps: 8);

  test('finish stores the ratio and deletes the snapshot', () async {
    final s = container().read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    final id = (await db.select(db.workouts).getSingle()).id;
    expect(await setting(SettingsRepo.estimateSnapKey(id)), '$base');
    await s.completeSet(v);
    clock = clock.add(const Duration(seconds: base * 2));
    await s.finish();
    expect(await setting(SettingsRepo.estimateSnapKey(id)), isNull);
    expect(
      SettingsRepo.parseRatios(
        await setting(SettingsRepo.estimateRatioKey(routineId)),
      ),
      [2.0],
    );
  });

  test('discard stores no ratio and deletes the snapshot', () async {
    final s = container().read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    final id = (await db.select(db.workouts).getSingle()).id;
    await s.discard();
    expect(await setting(SettingsRepo.estimateSnapKey(id)), isNull);
    expect(await setting(SettingsRepo.estimateRatioKey(routineId)), isNull);
  });

  test('an out-of-range ratio is dropped', () async {
    final s = container().read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    await s.completeSet(v);
    clock = clock.add(const Duration(hours: 12));
    await s.finish();
    expect(await setting(SettingsRepo.estimateRatioKey(routineId)), isNull);
  });

  test('deleting a routine deletes its ratio key', () async {
    await db
        .into(db.settings)
        .insert(
          SettingsCompanion.insert(
            key: SettingsRepo.estimateRatioKey(routineId),
            value: '[1.2]',
          ),
        );
    await routines.delete(routineId);
    expect(await setting(SettingsRepo.estimateRatioKey(routineId)), isNull);
  });

  Future<void> finished(DateTime start, int seconds) => db
      .into(db.workouts)
      .insert(
        WorkoutsCompanion.insert(
          startedAt: start,
          finishedAt: Value(start.add(Duration(seconds: seconds))),
          routineId: Value(routineId),
        ),
      );

  test('backfill seeds the last 5 workouts once', () async {
    for (var i = 0; i < 6; i++) {
      await finished(DateTime(2026, 2, 1 + i), base + i * 20);
    }
    final service = EstimateService(db);
    await service.backfillIfNeeded();
    final key = SettingsRepo.estimateRatioKey(routineId);
    final first = SettingsRepo.parseRatios(await setting(key));
    expect(first.length, 5);
    expect(first.first, closeTo((base + 20) / base, 1e-9));
    expect(await setting(SettingsRepo.estimateBackfilledKey), 'true');

    await finished(DateTime(2026, 2, 20), base);
    await service.backfillIfNeeded();
    expect(SettingsRepo.parseRatios(await setting(key)), first);
  });

  test('backfill keeps a ratio a finish stored first', () async {
    await finished(DateTime(2026, 2, 1), base);
    await finished(DateTime(2026, 2, 2), base * 2);
    await db
        .into(db.settings)
        .insert(
          SettingsCompanion.insert(
            key: SettingsRepo.estimateRatioKey(routineId),
            value: '[2.0]',
          ),
        );
    await EstimateService(db).backfillIfNeeded();
    expect(
      SettingsRepo.parseRatios(
        await setting(SettingsRepo.estimateRatioKey(routineId)),
      ),
      [1.0, 2.0],
    );
  });
}
