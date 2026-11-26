/// Where an exercise fits in a session, beyond its database category.
enum RoutinePhase {
  warmup('Warm-up'),
  cooldown('Cool-down');

  const RoutinePhase(this.label);
  final String label;
}

/// Phases of [exerciseId] in the bundled tag list; empty for untagged and
/// custom exercises.
Set<RoutinePhase> phasesFor(
  String exerciseId,
  Map<String, Set<RoutinePhase>> tags,
) => tags[exerciseId] ?? const {};

/// Decodes `routine_phase.json` (id to ["warmup" | "cooldown", ...]).
Map<String, Set<RoutinePhase>> parseRoutinePhaseTags(
  Map<String, dynamic> raw,
) => {
  for (final e in raw.entries)
    e.key: {
      for (final v in e.value as List)
        RoutinePhase.values.firstWhere((p) => p.name == v),
    },
};

/// Display name for a database category value.
String categoryLabel(String category) => switch (category) {
  'strength' => 'Strength',
  'stretching' => 'Stretching',
  'plyometrics' => 'Plyometrics',
  'cardio' => 'Cardio',
  'powerlifting' => 'Powerlifting',
  'olympic weightlifting' => 'Olympic weightlifting',
  'strongman' => 'Strongman',
  _ =>
    category.isEmpty
        ? category
        : category[0].toUpperCase() + category.substring(1),
};
