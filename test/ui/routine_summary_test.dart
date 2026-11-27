import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';

Exercise _ex(SetType t) => Exercise(
  id: 'x',
  name: 'X',
  category: 'strength',
  primaryMuscles: const [],
  secondaryMuscles: const [],
  instructions: const [],
  images: const [],
  setType: t,
  isCustom: false,
  archived: false,
);

RoutineExercise _item({int sets = 4, int? reps, int? secs, int rest = 120}) =>
    RoutineExercise(
      id: 1,
      routineId: 1,
      exerciseId: 'x',
      position: 0,
      targetSets: sets,
      targetReps: reps,
      targetSeconds: secs,
      restSeconds: rest,
    );

void main() {
  test('formatRest is m:ss', () {
    expect(formatRest(120), '2:00');
    expect(formatRest(90), '1:30');
    expect(formatRest(5), '0:05');
  });

  test('timed summary uses m:ss from 60 s', () {
    expect(
      routineItemSummary(_item(sets: 1, secs: 600, rest: 60), _ex(SetType.timed)),
      '1 × 10:00 · rest 1:00',
    );
  });

  test('summary lines', () {
    expect(
      routineItemSummary(_item(reps: 8), _ex(SetType.weightReps)),
      '4 sets × 8 · rest 2:00',
    );
    expect(
      routineItemSummary(
        _item(sets: 3, secs: 30, rest: 90),
        _ex(SetType.timed),
      ),
      '3 × 30 s · rest 1:30',
    );
    expect(
      routineItemSummary(_item(), _ex(SetType.bodyweightReps)),
      '4 sets · rest 2:00',
    );
  });
}
