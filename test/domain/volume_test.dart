import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/volume.dart';

void main() {
  test('same group counted once per set', () {
    expect(groupCredit(MuscleGroup.back, [Muscle.lats], [Muscle.middleBack]), 1.0);
    expect(groupCredit(MuscleGroup.biceps, [Muscle.lats], [Muscle.biceps]), 0.5);
    expect(groupCredit(MuscleGroup.chest, [Muscle.lats], [Muscle.biceps]), 0.0);
  });
  test('planned multiplies sets by times per week', () {
    final r = plannedWeeklySets([PlannedItem([Muscle.chest], [Muscle.triceps], 4, 2)]);
    expect(r[MuscleGroup.chest], 8);
    expect(r[MuscleGroup.triceps], 4);
    expect(r[MuscleGroup.hamstrings], 0);
    expect(r.length, MuscleGroup.values.length);
  });
  test('actual ignores warm-ups and sets older than 7 days', () {
    final now = DateTime(2026, 11, 22, 12);
    final r = actualSets([
      LoggedSet([Muscle.chest], [], false, now.subtract(const Duration(days: 1))),
      LoggedSet([Muscle.chest], [], true, now.subtract(const Duration(days: 1))),
      LoggedSet([Muscle.chest], [], false, now.subtract(const Duration(days: 8))),
      LoggedSet([Muscle.chest], [], false, now.subtract(const Duration(days: 7))),
    ], now: now);
    expect(r[MuscleGroup.chest], 1);
  });
  test('status', () {
    expect(statusFor(0, 10), VolumeStatus.missing);
    expect(statusFor(2, 10), VolumeStatus.low);
    expect(statusFor(10, 10), VolumeStatus.ok);
    expect(statusFor(0, null), VolumeStatus.notTracked);
  });
}
