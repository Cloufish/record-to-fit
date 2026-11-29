import 'package:flutter/foundation.dart';

import '../data/db.dart';
import 'muscles.dart';
import 'routine_phase.dart';

/// Pure filter over exercises; also used as the library screen's UI state.
@immutable
class ExerciseFilter {
  const ExerciseFilter({
    this.query = '',
    Set<MuscleGroup>? groups,
    Set<String>? equipment,
    Set<String>? categories,
    Set<RoutinePhase>? phases,
    this.favoritesOnly = false,
  }) : groups = groups ?? const {},
       equipment = equipment ?? const {},
       categories = categories ?? allCategories,
       phases = phases ?? const {};

  static const allCategories = {
    'strength',
    'powerlifting',
    'olympic weightlifting',
    'strongman',
    'plyometrics',
    'cardio',
    'stretching',
  };

  final String query;

  /// Empty = any group.
  final Set<MuscleGroup> groups;

  /// Empty = any equipment. Exercises without equipment count as `other`.
  final Set<String> equipment;
  final Set<String> categories;

  /// Empty = off. Otherwise the exercise needs any selected phase and
  /// [categories] is ignored.
  final Set<RoutinePhase> phases;

  /// Only exercises whose id is in `favorites` (see [matches]).
  final bool favoritesOnly;

  /// [tags] is the bundled warm-up / cool-down list; custom exercises have
  /// none, so they never match while a phase is selected.
  bool matches(
    Exercise e, {
    Map<String, Set<RoutinePhase>> tags = const {},
    Set<String> favorites = const {},
  }) {
    if (favoritesOnly && !favorites.contains(e.id)) return false;
    if (phases.isNotEmpty) {
      if (!phasesFor(e.id, tags).any(phases.contains)) return false;
    } else if (!categories.contains(e.category)) {
      return false;
    }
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
    Set<RoutinePhase>? phases,
    bool? favoritesOnly,
  }) => ExerciseFilter(
    favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    query: query ?? this.query,
    groups: groups ?? this.groups,
    equipment: equipment ?? this.equipment,
    categories: categories ?? this.categories,
    phases: phases ?? this.phases,
  );

  @override
  bool operator ==(Object other) =>
      other is ExerciseFilter &&
      other.query == query &&
      setEquals(other.groups, groups) &&
      setEquals(other.equipment, equipment) &&
      setEquals(other.categories, categories) &&
      setEquals(other.phases, phases) &&
      other.favoritesOnly == favoritesOnly;

  @override
  int get hashCode => Object.hash(
    query,
    Object.hashAllUnordered(groups),
    Object.hashAllUnordered(equipment),
    Object.hashAllUnordered(categories),
    Object.hashAllUnordered(phases),
    favoritesOnly,
  );
}
