import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/exercise_filter.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/routine_phase.dart';
import 'package:record_to_fit/domain/set_type.dart';

Exercise ex({
  String id = 'x',
  String name = 'Bench Press',
  String category = 'strength',
  String? equipment = 'barbell',
  List<String> primary = const ['chest'],
  List<String> secondary = const [],
}) =>
    Exercise(
      id: id,
      name: name,
      category: category,
      equipment: equipment,
      level: null,
      primaryMuscles: primary,
      secondaryMuscles: secondary,
      instructions: const [],
      images: const [],
      setType: SetType.weightReps,
      isCustom: false,
      archived: false,
    );

void main() {
  test('default filter shows every category', () {
    final f = ExerciseFilter();
    expect(f.matches(ex(category: 'stretching')), isTrue);
    expect(f.matches(ex(category: 'cardio')), isTrue);
    expect(f.matches(ex(category: 'strength')), isTrue);
  });
  test('deselected category is hidden', () {
    final f = ExerciseFilter(categories: {'strength'});
    expect(f.matches(ex(category: 'stretching')), isFalse);
  });

  group('phase chips', () {
    final tags = {
      'run': {RoutinePhase.warmup},
      'circles': {RoutinePhase.warmup},
      'hamstring': {RoutinePhase.cooldown},
      'both': {RoutinePhase.warmup, RoutinePhase.cooldown},
    };
    final run = ex(id: 'run', name: 'Run', category: 'cardio');
    final circles = ex(
      id: 'circles',
      name: 'Arm Circles',
      category: 'stretching',
    );
    final ham = ex(id: 'hamstring', name: 'Hamstring', category: 'stretching');
    final both = ex(id: 'both', name: 'Both', category: 'stretching');
    final untagged = ex(id: 'u', name: 'Static', category: 'stretching');

    test('warm-up shows tagged, hides untagged', () {
      final f = ExerciseFilter(phases: {RoutinePhase.warmup});
      expect(f.matches(run, tags: tags), isTrue);
      expect(f.matches(circles, tags: tags), isTrue);
      expect(f.matches(both, tags: tags), isTrue);
      expect(f.matches(ham, tags: tags), isFalse);
      expect(f.matches(untagged, tags: tags), isFalse);
    });
    test('both chips are a union', () {
      final f = ExerciseFilter(
        phases: {RoutinePhase.warmup, RoutinePhase.cooldown},
      );
      expect(f.matches(run, tags: tags), isTrue);
      expect(f.matches(ham, tags: tags), isTrue);
      expect(f.matches(untagged, tags: tags), isFalse);
    });
    test('chip overrides category deselection', () {
      final f = ExerciseFilter(
        categories: {'strength'},
        phases: {RoutinePhase.warmup},
      );
      expect(f.matches(run, tags: tags), isTrue);
    });
    test('chip ANDs with search and muscle', () {
      final f = ExerciseFilter(
        phases: {RoutinePhase.warmup},
        query: 'arm',
        groups: {MuscleGroup.back},
      );
      expect(f.matches(circles, tags: tags), isFalse); // chest
      expect(
        f.matches(
          ex(id: 'circles', name: 'Arm Circles', primary: ['lats']),
          tags: tags,
        ),
        isTrue,
      );
      expect(f.matches(run, tags: tags), isFalse);
    });
    test('custom exercises hidden while a chip is on', () {
      final f = ExerciseFilter(phases: {RoutinePhase.cooldown});
      expect(f.matches(ex(id: 'custom-1'), tags: tags), isFalse);
    });
  });
  test('home filter: body only + dumbbell', () {
    final f = ExerciseFilter(equipment: {'body only', 'dumbbell'});
    expect(f.matches(ex(equipment: 'barbell')), isFalse);
    expect(f.matches(ex(equipment: 'dumbbell')), isTrue);
  });
  test('null equipment is treated as other', () {
    expect(ExerciseFilter(equipment: {'other'}).matches(ex(equipment: null)),
        isTrue);
    expect(ExerciseFilter(equipment: {'barbell'}).matches(ex(equipment: null)),
        isFalse);
  });
  test('group filter matches primary muscles only', () {
    final f = ExerciseFilter(groups: {MuscleGroup.back});
    expect(f.matches(ex(primary: ['lats'])), isTrue);
    expect(f.matches(ex(primary: ['biceps'], secondary: ['lats'])), isFalse);
  });
  test('query is case-insensitive substring', () {
    final f = ExerciseFilter(query: 'BENCH');
    expect(f.matches(ex(name: 'Incline bench press')), isTrue);
    expect(f.matches(ex(name: 'Squat')), isFalse);
  });
  test('copyWith and equality', () {
    final a = ExerciseFilter(query: 'a');
    expect(a.copyWith(), a);
    expect(a.copyWith(query: 'b'), isNot(a));
    expect(a.copyWith(groups: {MuscleGroup.back}).groups, {MuscleGroup.back});
  });
}
