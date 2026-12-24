import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/muscle_volume.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/recovery.dart';

MuscleSet _set(
  DateTime at, {
  List<Muscle> primary = const [Muscle.chest],
  List<Muscle> secondary = const [Muscle.triceps],
  bool warmup = false,
  String category = 'strength',
}) => MuscleSet(
  exerciseName: 'x',
  primary: primary,
  secondary: secondary,
  completedAt: at,
  isWarmup: warmup,
  category: category,
);

void main() {
  final now = DateTime(2026, 12, 24, 12);

  test('nothing logged: every group fresh, never worked', () {
    final r = muscleRecovery(const [], now);
    expect(r.length, MuscleGroup.values.length);
    for (final g in r.values) {
      expect(g.state, RecoveryState.fresh);
      expect(g.lastWorked, isNull);
      expect(g.freshAt, isNull);
    }
  });

  test('five chest sets just now need rest; triceps get half credit', () {
    final sets = [for (var i = 0; i < 5; i++) _set(now)];
    final r = muscleRecovery(sets, now);
    expect(r[MuscleGroup.chest]!.fatigue, 5);
    expect(r[MuscleGroup.chest]!.state, RecoveryState.needsRest);
    expect(r[MuscleGroup.triceps]!.fatigue, 2.5);
    expect(r[MuscleGroup.triceps]!.state, RecoveryState.recovering);
    expect(r[MuscleGroup.quads]!.state, RecoveryState.fresh);
    expect(r[MuscleGroup.chest]!.lastWorked, now);
  });

  test('fatigue fades linearly; fresh time is when it drops under 1', () {
    final sets = [for (var i = 0; i < 4; i++) _set(now)];
    // Chest recovers over 72 h: 4 * (1 - t/72) < 1 once t > 54 h.
    final r = muscleRecovery(sets, now);
    expect(r[MuscleGroup.chest]!.freshAt, now.add(const Duration(hours: 55)));
    final later = muscleRecovery(sets, now.add(const Duration(hours: 36)));
    expect(later[MuscleGroup.chest]!.fatigue, closeTo(2, 1e-9));
    expect(later[MuscleGroup.chest]!.state, RecoveryState.recovering);
    final done = muscleRecovery(sets, now.add(const Duration(hours: 72)));
    expect(done[MuscleGroup.chest]!.fatigue, 0);
    expect(done[MuscleGroup.chest]!.lastWorked, isNull);
  });

  test('small groups recover faster than large ones', () {
    final sets = [
      for (var i = 0; i < 4; i++)
        _set(now, primary: const [Muscle.biceps], secondary: const []),
      for (var i = 0; i < 4; i++)
        _set(now, primary: const [Muscle.quadriceps], secondary: const []),
    ];
    final r = muscleRecovery(sets, now.add(const Duration(hours: 40)));
    expect(r[MuscleGroup.biceps]!.state, RecoveryState.fresh);
    expect(r[MuscleGroup.quads]!.state, RecoveryState.recovering);
  });

  test('warm-ups, stretching, cardio and future sets are ignored', () {
    final sets = [
      _set(now, warmup: true),
      _set(now, category: 'stretching'),
      _set(now, category: 'cardio'),
      _set(now.add(const Duration(hours: 1))),
    ];
    final r = muscleRecovery(sets, now);
    expect(r[MuscleGroup.chest]!.fatigue, 0);
  });

  test('a group counts one muscle once per set, at its highest share', () {
    // Lats primary and middle back secondary are both "back".
    final sets = [
      _set(
        now,
        primary: const [Muscle.lats],
        secondary: const [Muscle.middleBack, Muscle.biceps],
      ),
    ];
    final r = muscleRecovery(sets, now);
    expect(r[MuscleGroup.back]!.fatigue, 1);
    expect(r[MuscleGroup.biceps]!.fatigue, 0.5);
  });

  test('map shading follows the group and caps at 1', () {
    final sets = [for (var i = 0; i < 10; i++) _set(now)];
    final shade = recoveryIntensity(muscleRecovery(sets, now));
    expect(shade[Muscle.chest], 1);
    expect(shade[Muscle.triceps], closeTo(5 / 6, 1e-9));
    expect(shade.containsKey(Muscle.quadriceps), isFalse);
  });

  test('a routine hitting a resting group is flagged; stretching is not', () {
    Exercise e(String id, String cat, List<String> primary) => Exercise(
      id: id,
      name: id,
      category: cat,
      primaryMuscles: primary,
      secondaryMuscles: const [],
      instructions: const [],
      images: const [],
      setType: SetType.weightReps,
      isCustom: false,
      archived: false,
    );
    final r = muscleRecovery([for (var i = 0; i < 5; i++) _set(now)], now);
    expect(
      restingGroupsHit([
        e('press', 'strength', ['chest', 'triceps']),
        e('squat', 'strength', ['quadriceps']),
      ], r),
      [MuscleGroup.chest],
    );
    expect(
      restingGroupsHit([
        e('pec', 'stretching', ['chest']),
      ], r),
      isEmpty,
    );
  });
}
