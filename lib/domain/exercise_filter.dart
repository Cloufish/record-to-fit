import 'package:flutter/foundation.dart';

import '../data/db.dart';
import 'muscles.dart';

/// Pure filter over exercises; also used as the library screen's UI state.
@immutable
class ExerciseFilter {
  const ExerciseFilter({
    this.query = '',
    Set<MuscleGroup>? groups,
    Set<String>? equipment,
    Set<String>? categories,
  })  : groups = groups ?? const {},
        equipment = equipment ?? const {},
        categories = categories ?? strengthCategories;

  static const strengthCategories = {
    'strength',
    'powerlifting',
    'olympic weightlifting',
    'strongman',
    'plyometrics',
  };

  final String query;

  /// Empty = any group.
  final Set<MuscleGroup> groups;

  /// Empty = any equipment. Exercises without equipment count as `other`.
  final Set<String> equipment;
  final Set<String> categories;

  bool matches(Exercise e) {
    if (!categories.contains(e.category)) return false;
    if (query.isNotEmpty &&
        !e.name.toLowerCase().contains(query.toLowerCase())) {
      return false;
    }
    if (equipment.isNotEmpty && !equipment.contains(e.equipment ?? 'other')) {
      return false;
    }
    if (groups.isNotEmpty) {
      final hit = e.primaryMuscles.any((s) {
        final m = Muscle.fromDb(s);
        return m != null && groups.contains(groupOf(m));
      });
      if (!hit) return false;
    }
    return true;
  }

  ExerciseFilter copyWith({
    String? query,
    Set<MuscleGroup>? groups,
    Set<String>? equipment,
    Set<String>? categories,
  }) =>
      ExerciseFilter(
        query: query ?? this.query,
        groups: groups ?? this.groups,
        equipment: equipment ?? this.equipment,
        categories: categories ?? this.categories,
      );

  @override
  bool operator ==(Object other) =>
      other is ExerciseFilter &&
      other.query == query &&
      setEquals(other.groups, groups) &&
      setEquals(other.equipment, equipment) &&
      setEquals(other.categories, categories);

  @override
  int get hashCode => Object.hash(
        query,
        Object.hashAllUnordered(groups),
        Object.hashAllUnordered(equipment),
        Object.hashAllUnordered(categories),
      );
}
