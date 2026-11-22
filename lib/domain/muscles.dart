enum Muscle {
  abdominals('abdominals'),
  abductors('abductors'),
  adductors('adductors'),
  biceps('biceps'),
  calves('calves'),
  chest('chest'),
  forearms('forearms'),
  glutes('glutes'),
  hamstrings('hamstrings'),
  lats('lats'),
  lowerBack('lower back'),
  middleBack('middle back'),
  neck('neck'),
  quadriceps('quadriceps'),
  shoulders('shoulders'),
  traps('traps'),
  triceps('triceps');

  const Muscle(this.dbName);

  /// The string free-exercise-db (and our database) uses for this muscle.
  final String dbName;

  static Muscle? fromDb(String s) {
    for (final m in Muscle.values) {
      if (m.dbName == s) return m;
    }
    return null;
  }
}

enum MuscleGroup {
  chest('Chest'),
  back('Back'),
  shoulders('Shoulders'),
  biceps('Biceps'),
  triceps('Triceps'),
  forearms('Forearms'),
  core('Core'),
  quads('Quads'),
  hamstrings('Hamstrings'),
  glutes('Glutes'),
  calves('Calves'),
  hips('Hips'),
  neck('Neck');

  const MuscleGroup(this.label);

  final String label;
}

MuscleGroup groupOf(Muscle m) => switch (m) {
      Muscle.chest => MuscleGroup.chest,
      Muscle.lats ||
      Muscle.middleBack ||
      Muscle.lowerBack ||
      Muscle.traps =>
        MuscleGroup.back,
      Muscle.shoulders => MuscleGroup.shoulders,
      Muscle.biceps => MuscleGroup.biceps,
      Muscle.triceps => MuscleGroup.triceps,
      Muscle.forearms => MuscleGroup.forearms,
      Muscle.abdominals => MuscleGroup.core,
      Muscle.quadriceps => MuscleGroup.quads,
      Muscle.hamstrings => MuscleGroup.hamstrings,
      Muscle.glutes => MuscleGroup.glutes,
      Muscle.calves => MuscleGroup.calves,
      Muscle.abductors || Muscle.adductors => MuscleGroup.hips,
      Muscle.neck => MuscleGroup.neck,
    };

/// Weekly set-count warning thresholds; null means warnings are off.
const Map<MuscleGroup, int?> defaultThresholds = {
  MuscleGroup.chest: 10,
  MuscleGroup.back: 10,
  MuscleGroup.shoulders: 10,
  MuscleGroup.biceps: 10,
  MuscleGroup.triceps: 10,
  MuscleGroup.core: 10,
  MuscleGroup.quads: 10,
  MuscleGroup.hamstrings: 10,
  MuscleGroup.glutes: 10,
  MuscleGroup.calves: 10,
  MuscleGroup.forearms: null,
  MuscleGroup.hips: null,
  MuscleGroup.neck: null,
};
