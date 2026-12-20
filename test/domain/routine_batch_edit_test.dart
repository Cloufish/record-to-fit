import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/routine_batch_edit.dart';
import 'package:record_to_fit/domain/set_type.dart';

Exercise _ex(String id, SetType type) => Exercise(
  id: id,
  name: 'Ex $id',
  category: 'strength',
  primaryMuscles: const ['chest'],
  secondaryMuscles: const [],
  instructions: const [],
  images: const [],
  setType: type,
  isCustom: false,
  archived: false,
);

RoutineExercise _line(int id, String exId, {SetType? override}) =>
    RoutineExercise(
      id: id,
      routineId: 1,
      exerciseId: exId,
      position: id,
      targetSets: 3,
      targetReps: 8,
      targetWeightKg: 50,
      targetSeconds: 30,
      restSeconds: 90,
      setType: override,
    );

void main() {
  final weighted = (_line(1, 'w'), _ex('w', SetType.weightReps));
  final bodyweight = (_line(2, 'b'), _ex('b', SetType.bodyweightReps));
  final timed = (_line(3, 't'), _ex('t', SetType.timed));
  final assisted = (_line(4, 'a'), _ex('a', SetType.assisted));
  final all = [weighted, bodyweight, timed, assisted];

  test('empty edit writes nothing', () {
    expect(const BatchEdit().isEmpty, isTrue);
    expect(batchEditCompanions(all, const BatchEdit()), isEmpty);
  });

  test('rest and sets go to every line and nothing else', () {
    final cs = batchEditCompanions(
      all,
      const BatchEdit(restSeconds: 120, sets: 4),
    );
    expect([for (final c in cs) c.id.value], [1, 2, 3, 4]);
    for (final c in cs) {
      expect(c.restSeconds.value, 120);
      expect(c.targetSets.value, 4);
      expect(c.targetReps.present, isFalse);
      expect(c.targetSeconds.present, isFalse);
      expect(c.targetWeightKg.present, isFalse);
      expect(c.setType.present, isFalse);
    }
  });

  test('duration only touches timed lines', () {
    final cs = batchEditCompanions(all, const BatchEdit(seconds: 45));
    expect([for (final c in cs) c.id.value], [3]);
    expect(cs.single.targetSeconds.value, 45);
  });

  test('reps only touch rep lines', () {
    final cs = batchEditCompanions(all, const BatchEdit(reps: 12));
    expect([for (final c in cs) c.id.value], [1, 2, 4]);
    for (final c in cs) {
      expect(c.targetReps.value, 12);
    }
  });

  test('weight only touches weighted and assisted lines', () {
    final cs = batchEditCompanions(all, const BatchEdit(weightKg: 60));
    expect([for (final c in cs) c.id.value], [1, 4]);
    for (final c in cs) {
      expect(c.targetWeightKg.value, 60);
    }
  });

  test('a line override decides which fields apply', () {
    // A timed exercise logged as reps on this line.
    final asReps = (
      _line(5, 't', override: SetType.bodyweightReps),
      _ex('t', SetType.timed),
    );
    expect(
      batchEditCompanions([asReps], const BatchEdit(seconds: 45)),
      isEmpty,
    );
    expect(
      batchEditCompanions([asReps], const BatchEdit(reps: 10)).single
          .targetReps
          .value,
      10,
    );
  });

  test('applicability counts', () {
    expect(batchApplicability(all), (reps: 3, seconds: 1, weight: 2));
  });
}
