import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/bodyweight_load.dart';
import 'package:record_to_fit/domain/set_type.dart';

double _load(
  SetType t, {
  String? cat,
  double? w,
  int? reps,
  int? secs,
  double share = 1,
  double? bw,
}) => effectiveLoadKg(
  type: t,
  category: cat,
  weightKg: w,
  reps: reps,
  seconds: secs,
  share: share,
  bodyWeightKg: bw,
);

void main() {
  group('defaultShareFor', () {
    test('keyword table, first match wins', () {
      expect(defaultShareFor('Knee Push-Up'), 0.5);
      expect(defaultShareFor('Push-Ups'), 0.65);
      expect(defaultShareFor('Pullups'), 1.0);
      expect(defaultShareFor('Pistol Squat'), 0.85);
      expect(defaultShareFor('Plank'), 0.7);
      expect(defaultShareFor('Inverted Row'), 0.6);
      expect(defaultShareFor('Crunch'), 0.3);
    });
  });

  group('effectiveLoadKg', () {
    test('bodyweight reps', () {
      expect(
        _load(SetType.bodyweightReps, reps: 10, share: 0.65, bw: 80),
        closeTo(520, 1e-9),
      );
    });
    test('added weight on a pull-up', () {
      expect(
        _load(SetType.bodyweightReps, w: 10, reps: 10, bw: 80),
        closeTo(900, 1e-9),
      );
    });
    test('assisted', () {
      expect(
        _load(SetType.assisted, w: 30, reps: 5, bw: 80),
        closeTo(250, 1e-9),
      );
    });
    test('assistance above body weight gives 0', () {
      expect(_load(SetType.assisted, w: 100, reps: 5, bw: 80), 0);
    });
    test('plank hold counts as reps', () {
      expect(
        _load(SetType.timed, cat: 'strength', secs: 45, share: 0.65, bw: 80),
        closeTo(780, 1e-9),
      );
    });
    test('cardio and stretching holds give 0', () {
      expect(_load(SetType.timed, cat: 'cardio', secs: 600, bw: 80), 0);
      expect(_load(SetType.timed, cat: 'stretching', secs: 60, bw: 80), 0);
    });
    test('weightReps is weight x reps', () {
      expect(_load(SetType.weightReps, w: 100, reps: 5, bw: 80), 500);
    });
    test(
      'no body weight falls back to added weight only, assisted gives 0',
      () {
        expect(_load(SetType.bodyweightReps, w: 10, reps: 10), 100);
        expect(_load(SetType.bodyweightReps, reps: 10), 0);
        expect(_load(SetType.timed, cat: 'strength', w: 6, secs: 30), 60);
        expect(_load(SetType.assisted, w: 30, reps: 5), 0);
      },
    );
  });

  group('bodyWeightOn', () {
    final h = [
      (DateTime(2026, 11, 1), 82.0),
      (DateTime(2026, 11, 10, 8), 80.0),
      (DateTime(2026, 11, 20), 79.0),
    ];
    test('latest on or before the day', () {
      expect(bodyWeightOn(DateTime(2026, 11, 10, 23), h), 80);
      expect(bodyWeightOn(DateTime(2026, 11, 15), h), 80);
      expect(bodyWeightOn(DateTime(2026, 12, 1), h), 79);
    });
    test('earliest later entry when none before', () {
      expect(bodyWeightOn(DateTime(2026, 10, 1), h), 82);
    });
    test('empty gives null', () {
      expect(bodyWeightOn(DateTime(2026, 11, 1), const []), isNull);
    });
  });
}
