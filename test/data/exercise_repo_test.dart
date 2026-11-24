import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/exercise_repo.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  late Directory dir;
  late ExerciseRepo repo;

  setUp(() {
    db = AppDatabase.forTesting();
    dir = Directory.systemTemp.createTempSync('repo_test');
    repo = ExerciseRepo(db, dir);
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<String> make({String? photoPath}) => repo.createCustom(
    name: 'My Curl',
    primary: [Muscle.biceps],
    secondary: [Muscle.forearms],
    equipment: 'dumbbell',
    setType: SetType.weightReps,
    photoPath: photoPath,
  );

  test('createCustom stores a custom row', () async {
    final id = await make();
    expect(id, startsWith('custom_'));
    final e = await repo.get(id);
    expect(e.isCustom, isTrue);
    expect(e.primaryMuscles, ['biceps']);
    expect(e.secondaryMuscles, ['forearms']);
    expect(e.category, 'strength');
    expect(e.images, isEmpty);
  });

  test('createCustom copies photo into app docs', () async {
    final src = File('${dir.path}/src.jpg')..writeAsBytesSync([1, 2, 3]);
    final e = await repo.get(await make(photoPath: src.path));
    expect(e.images, hasLength(1));
    expect(e.images.first, startsWith('file:'));
    final copied = File(e.images.first.substring(5));
    expect(copied.existsSync(), isTrue);
    expect(copied.path, contains('custom_exercises'));
    expect(copied.readAsBytesSync(), [1, 2, 3]);
  });

  test('setSetType updates', () async {
    final id = await make();
    await repo.setSetType(id, SetType.timed);
    expect((await repo.get(id)).setType, SetType.timed);
  });

  test('deleting unused custom exercise removes it', () async {
    final id = await make();
    await repo.deleteCustom(id);
    expect(await db.select(db.exercises).get(), isEmpty);
  });

  test('deleting used custom exercise archives it', () async {
    final id = await make();
    final wid = await db
        .into(db.workouts)
        .insert(WorkoutsCompanion.insert(startedAt: DateTime(2026, 1, 1)));
    await db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: wid,
            exerciseId: id,
            exerciseOrder: 0,
            setIndex: 0,
            setType: SetType.weightReps,
            completedAt: DateTime(2026, 1, 1),
          ),
        );
    await repo.deleteCustom(id);
    expect((await repo.get(id)).archived, isTrue);
    expect(await repo.watchAll().first, isEmpty);
    expect(await repo.watchAll(includeArchived: true).first, hasLength(1));
    expect(await db.select(db.workoutSets).get(), hasLength(1));
  });

  test('deleteCustom refuses non-custom exercises', () async {
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'lib1',
            name: 'Lib',
            category: 'strength',
            primaryMuscles: const [],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    await repo.deleteCustom('lib1');
    expect(await db.select(db.exercises).get(), hasLength(1));
  });
}
