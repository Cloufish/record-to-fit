import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/cardio_migration.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;

  Future<void> add(
    String id,
    String category,
    SetType type, {
    bool custom = false,
  }) => db.into(db.exercises).insert(
    ExercisesCompanion.insert(
      id: id,
      name: id,
      category: category,
      primaryMuscles: const [],
      secondaryMuscles: const [],
      instructions: const [],
      images: const [],
      setType: type,
      isCustom: custom,
    ),
  );

  Future<SetType> typeOf(String id) async => (await (db.select(
    db.exercises,
  )..where((e) => e.id.equals(id))).getSingle()).setType;

  setUp(() => db = AppDatabase.forTesting());
  tearDown(() => db.close());

  test('converts library cardio weightReps to timed only', () async {
    await add('c1', 'cardio', SetType.weightReps);
    await add('c2', 'cardio', SetType.bodyweightReps);
    await add('c3', 'cardio', SetType.weightReps, custom: true);
    await add('s1', 'strength', SetType.weightReps);
    await migrateCardioTimed(db);
    expect(await typeOf('c1'), SetType.timed);
    expect(await typeOf('c2'), SetType.bodyweightReps);
    expect(await typeOf('c3'), SetType.weightReps);
    expect(await typeOf('s1'), SetType.weightReps);
  });

  test('runs once: later user changes survive', () async {
    await add('c1', 'cardio', SetType.weightReps);
    await migrateCardioTimed(db);
    await (db.update(db.exercises)..where((e) => e.id.equals('c1'))).write(
      const ExercisesCompanion(setType: Value(SetType.weightReps)),
    );
    await migrateCardioTimed(db);
    expect(await typeOf('c1'), SetType.weightReps);
  });
}
