import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/popularity.dart';
import 'package:record_to_fit/domain/set_type.dart';

Exercise ex(
  String id,
  String name, {
  String category = 'strength',
  String? equipment = 'barbell',
  String? level = 'intermediate',
  bool isCustom = false,
}) => Exercise(
  id: id,
  name: name,
  category: category,
  equipment: equipment,
  level: level,
  primaryMuscles: const ['chest'],
  secondaryMuscles: const [],
  instructions: const [],
  images: const [],
  setType: SetType.weightReps,
  isCustom: isCustom,
  archived: false,
);

void main() {
  group('ruleRating', () {
    test('barbell strength intermediate is 3', () {
      expect(
        ruleRating(
          category: 'strength',
          equipment: 'barbell',
          level: 'intermediate',
        ),
        3,
      );
    });
    test('stretching body only is 2', () {
      expect(
        ruleRating(
          category: 'stretching',
          equipment: 'body only',
          level: 'beginner',
        ),
        2,
      );
    });
    test('strongman other is 1', () {
      expect(
        ruleRating(category: 'strongman', equipment: 'other', level: null),
        1,
      );
    });
    test('expert barbell is 2', () {
      expect(
        ruleRating(category: 'strength', equipment: 'barbell', level: 'expert'),
        2,
      );
    });
    test('clamps to at least 1', () {
      expect(
        ruleRating(category: 'cardio', equipment: null, level: 'expert'),
        1,
      );
    });
  });

  group('popularityOf', () {
    test('curated id uses its value', () {
      expect(popularityOf(ex('a', 'A'), {'a': 5}), 5);
    });
    test('custom is 3', () {
      expect(
        popularityOf(ex('c', 'C', isCustom: true, equipment: 'other'), {}),
        3,
      );
    });
    test('other uses the rule', () {
      expect(popularityOf(ex('b', 'B', equipment: 'other'), {}), 2);
    });
  });

  group('sortExercises', () {
    final a = ex('a', 'Apple', equipment: 'other'); // 2 stars
    final b = ex('b', 'banana', equipment: 'other'); // 2 stars
    final c = ex('c', 'Cherry'); // 3 stars
    final d = ex('d', 'Date', equipment: 'other'); // curated 5

    List<String> ids(LibrarySort s, Map<String, int> usage) => sortExercises(
      [a, b, c, d],
      sort: s,
      usage: usage,
      curated: {'d': 5},
    ).map((e) => e.id).toList();

    test('usage beats stars', () {
      expect(ids(LibrarySort.popular, {'a': 1}).first, 'a');
    });
    test('stars beat name, ties by name case-insensitively', () {
      expect(ids(LibrarySort.popular, {}), ['d', 'c', 'a', 'b']);
    });
    test('alphabetical ignores usage and stars', () {
      expect(ids(LibrarySort.alphabetical, {'d': 9}), ['a', 'b', 'c', 'd']);
    });
  });
}
