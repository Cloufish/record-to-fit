import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/muscles.dart';

void main() {
  test('back group collects lats, middle back, lower back, traps', () {
    for (final m in [Muscle.lats, Muscle.middleBack, Muscle.lowerBack, Muscle.traps]) {
      expect(groupOf(m), MuscleGroup.back);
    }
    expect(groupOf(Muscle.abdominals), MuscleGroup.core);
    expect(groupOf(Muscle.abductors), MuscleGroup.hips);
    expect(groupOf(Muscle.quadriceps), MuscleGroup.quads);
  });
  test('fromDb parses spaced names', () {
    expect(Muscle.fromDb('lower back'), Muscle.lowerBack);
    expect(Muscle.fromDb('nonsense'), isNull);
  });
  test('fromDb/dbName round-trip for every muscle and all db strings parse', () {
    for (final m in Muscle.values) {
      expect(Muscle.fromDb(m.dbName), m);
    }
    for (final s in [
      'abdominals','abductors','adductors','biceps','calves','chest','forearms',
      'glutes','hamstrings','lats','lower back','middle back','neck','quadriceps',
      'shoulders','traps','triceps'
    ]) {
      expect(Muscle.fromDb(s), isNotNull, reason: s);
    }
  });
  test('group labels', () {
    expect(MuscleGroup.quads.label, 'Quads');
    expect(MuscleGroup.core.label, 'Core');
    expect(MuscleGroup.values.map((g) => g.label).toList(), [
      'Chest','Back','Shoulders','Biceps','Triceps','Forearms','Core','Quads',
      'Hamstrings','Glutes','Calves','Hips','Neck'
    ]);
  });
  test('default thresholds', () {
    expect(defaultThresholds[MuscleGroup.chest], 10);
    expect(defaultThresholds[MuscleGroup.neck], isNull);
    expect(defaultThresholds[MuscleGroup.forearms], isNull);
    expect(defaultThresholds[MuscleGroup.hips], isNull);
    expect(defaultThresholds.keys.toSet(), MuscleGroup.values.toSet());
  });
}
