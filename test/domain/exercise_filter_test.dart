import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/exercise_filter.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/set_type.dart';

Exercise ex({
  String name = 'Bench Press',
  String category = 'strength',
  String? equipment = 'barbell',
  List<String> primary = const ['chest'],
  List<String> secondary = const [],
}) =>
    Exercise(
      id: 'x',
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
  test('default filter hides stretching', () {
    final f = ExerciseFilter();
    expect(f.matches(ex(category: 'stretching')), isFalse);
    expect(f.matches(ex(category: 'strength')), isTrue);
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
